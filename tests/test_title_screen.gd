extends TestCase
## Ekran tytułowy Dunholm (#360): grafika z kodu i z palety, deterministyczna, logo i przyciski
## mieszczą się na 320×180, „Graj” zamyka ekran. Link do Discorda wspólny z Ustawieniami.
## Pod „Graj” ikony Google (konto) i Discord (#657).

const VIEW := Vector2(320, 180)
const WIDE := Vector2(400, 180)
const TALL := Vector2(320, 210)
const T := TitleScreen.Target


## Wszystkie piksele z palet: epoki I i II, ekranu tytułowego i UI (zasada 2 z CLAUDE.md), w każdej
## warstwie i w klatkach z piorunem i pociskami.
func test_art_uses_only_palette_colors() -> bool:
	var allowed := {}
	for c: Color in Palette.AGE_I + Palette.AGE_II + Palette.TITLE + Palette.UI:
		allowed[c.to_rgba32()] = true
	var size := Vector2i(VIEW)
	var layers := TitleArt.make_layers(size)
	var images: Array[Image] = []
	for key: String in layers:
		images.append(layers[key] as Image)
	for t: int in [0, _first_bolt(), 1200, 3300]:
		images.append(TitleArt.make_frame(size, t, layers))
	var bad := 0
	for img: Image in images:
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a != 0.0 and not allowed.has(c.to_rgba32()):
					bad += 1
	assert_eq(bad, 0, "piksele spoza palety")
	return true


func test_art_is_deterministic() -> bool:
	for v: Vector2 in [VIEW, WIDE, TALL]:
		var a := TitleArt.make_image(Vector2i(v))
		var b := TitleArt.make_image(Vector2i(v))
		assert_eq(a.get_size(), Vector2i(v), "rozmiar ekranu")
		assert_true(a.get_data() == b.get_data(), "ten sam rozmiar, te same piksele")
		var layers := TitleArt.make_layers(Vector2i(v))
		for t: int in [450, _first_bolt()]:
			var f1 := TitleArt.make_frame(Vector2i(v), t, layers)
			var f2 := TitleArt.make_frame(Vector2i(v), t, TitleArt.make_layers(Vector2i(v)))
			assert_true(f1.get_data() == f2.get_data(), "ten sam czas, ta sama klatka")
	return true


## Ekran żyje: klatki w różnych chwilach się różnią, płomienie mają różne klatki, a chmury płyną
## w całych pikselach, dalekie wolniej od bliskich.
func test_scene_is_animated() -> bool:
	var size := Vector2i(VIEW)
	var layers := TitleArt.make_layers(size)
	assert_true(TitleArt.make_frame(size, 0, layers).get_data() != TitleArt.make_frame(size, 300, layers).get_data(),
			"klatki się zmieniają")
	for f in TitleArt.FLAME_FRAMES:
		var a := TitleArt.make_flame(TitleArt.BRAZIER_FLAME, f, 1)
		var b := TitleArt.make_flame(TitleArt.BRAZIER_FLAME, (f + 1) % TitleArt.FLAME_FRAMES, 1)
		assert_true(a.get_data() != b.get_data(), "płomień się rusza")
		assert_true(not a.is_invisible(), "płomień nie jest pusty")
	assert_true(TitleArt.flame_frame(0, 0) != TitleArt.flame_frame(0, TitleArt.FLAME_MS), "klatka płomienia z czasem")
	for layer in TitleArt.CLOUD_LAYERS:
		assert_eq(TitleArt.cloud_offset(layer, 0), 0, "chmury startują od zera")
		var later := TitleArt.cloud_offset(layer, 10000)
		assert_eq(later, TitleArt.CLOUD_SPEED[layer] * 10, "chmury płyną ze stałą prędkością")
		assert_true(TitleArt.cloud_offset(layer, 10_000_000) < TitleArt.CLOUD_W, "przesunięcie się zawija")
	assert_true(TitleArt.CLOUD_SPEED[0] < TitleArt.CLOUD_SPEED[2], "paralaksa: dalekie wolniej")
	return true


## Burza: piorun bije w ciągu pierwszych kilkunastu sekund, krótko, i nie przy każdym okresie.
func test_lightning_strikes_now_and_then() -> bool:
	var bolt := 0
	var lit := 0
	var steps := 0
	for t in range(0, 60000, 10):
		steps += 1
		match TitleArt.flash(t):
			TitleArt.Flash.BOLT:
				bolt += 1
			TitleArt.Flash.LIT:
				lit += 1
	assert_true(_first_bolt() >= 0 and _first_bolt() < 15000, "pierwszy piorun w ciągu 15 s")
	assert_true(bolt > 0 and lit > 0, "piorun i rozświetlone chmury")
	assert_true(bolt + lit < steps / 20, "błysk to krótka chwila")
	for v: Vector2 in [VIEW, WIDE]:
		var at := TitleArt.bolt_at(Vector2i(v), _first_bolt())
		assert_true(at.x >= 0 and at.x + 32 <= int(v.x), "piorun na ekranie")
	return true


## Pociski lecą łukiem z boku ekranu i kończą lot na jednym z pożarów zamku.
func test_shots_land_on_fires() -> bool:
	var size := Vector2i(VIEW)
	var fires := TitleArt.blazes(size)
	var flights := 0
	var was_flying: Array[bool] = [false, false, false]
	var last: Array[Vector2i] = [TitleArt.NO_SHOT, TitleArt.NO_SHOT, TitleArt.NO_SHOT]
	for t in range(0, 40000, 10):
		for k in TitleArt.SHOTS:
			var p := TitleArt.shot_position(size, k, t)
			if p == TitleArt.NO_SHOT and was_flying[k]:
				flights += 1
				var near := false
				for f: Vector2i in fires:
					near = near or (absi(last[k].x - f.x) <= 3 and absi(last[k].y - f.y) <= 4)
				assert_true(near, "pocisk spada na pożar")
			was_flying[k] = p != TitleArt.NO_SHOT
			last[k] = p
	assert_true(flights >= 6, "pociski lecą co kilka sekund")
	return true


## Oblegający stoją u stóp skały po obu stronach, na ekranie i z dala od przycisków; są wśród nich
## pochodnie i sztandary, a żołnierze przestępują z nogi na nogę.
func test_attackers_at_the_foot() -> bool:
	for v: Vector2 in [VIEW, WIDE, TALL]:
		var size := Vector2i(v)
		var troops := TitleArt.attackers(size)
		var rects := TitleScreen.button_rects(v)
		var left := 0
		var kinds := {}
		for a: Vector3i in troops:
			var r := Rect2(a.x - TitleArt.SOLDIER.x / 2, a.y - TitleArt.SOLDIER.y, TitleArt.SOLDIER.x, TitleArt.SOLDIER.y)
			assert_true(r.position.x >= 0 and r.end.x <= v.x and r.end.y <= v.y, "żołnierz na ekranie")
			assert_true(r.position.y > v.y - 50, "u stóp skały")
			for b: Rect2 in rects:
				assert_true(not r.grow(2).intersects(b), "z dala od przycisków")
			left += 1 if a.x < int(v.x) / 2 else 0
			kinds[a.z / 2] = true
		assert_true(left > 0 and left < troops.size(), "oddziały z obu stron")
		assert_eq(kinds.size(), TitleArt.TROOPERS, "włócznie, pochodnie i sztandary")
	assert_true(TitleArt.make_soldier(0, true, 0).get_data() != TitleArt.make_soldier(0, true, 1).get_data(), "krok")
	return true


## Katapulta strzela: ramię naciągnięte z płonącym kamieniem, wyrzut tuż przed startem pocisku toru 0,
## który zaczyna lot z łyżki uniesionego ramienia. Katapulta mieści się na ekranie, z dala od przycisków.
func test_catapult_fires_shot_zero() -> bool:
	var size := Vector2i(VIEW)
	var at := TitleArt.catapult_at(size)
	var r := Rect2(Vector2(at), Vector2(TitleArt.CATAPULT))
	assert_true(r.position.x >= 0 and r.end.y <= VIEW.y, "katapulta na ekranie")
	for b: Rect2 in TitleScreen.button_rects(VIEW):
		assert_true(not r.intersects(b), "z dala od przycisków")
	for f in TitleArt.ARM_FRAMES - 1:
		assert_true(TitleArt.make_catapult(f).get_data() != TitleArt.make_catapult(f + 1).get_data(), "ramię się rusza")
	var launches := 0
	var loaded_seen := false
	for t in range(10, 30000, 10):
		loaded_seen = loaded_seen or (TitleArt.catapult_loaded(t) and TitleArt.catapult_frame(t) == 0)
		var now := TitleArt.shot_position(size, 0, t)
		var before := TitleArt.shot_position(size, 0, t - 10)
		if now != TitleArt.NO_SHOT and before == TitleArt.NO_SHOT:
			launches += 1
			assert_eq(TitleArt.catapult_frame(t), TitleArt.ARM_FRAMES - 1, "ramię w górze przy wyrzucie")
			assert_eq(TitleArt.catapult_frame(t - TitleArt.SWING_MS - 20), 0, "przed wyrzutem naciągnięte")
			assert_true(not TitleArt.catapult_loaded(t), "łyżka pusta po wyrzucie")
			assert_true(now.distance_to(at + Vector2i(15, 2)) < 14.0, "pocisk startuje z katapulty")
	assert_true(launches >= 4 and loaded_seen, "katapulta strzela co kilka sekund")
	return true


static func _first_bolt() -> int:
	for t in range(0, 60000, 10):
		if TitleArt.flash(t) == TitleArt.Flash.BOLT:
			return t
	return -1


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


# --- Motyw zimy i świąt (#729, ADR 0142) ---------------------------------------------------------

static func _winter(festive: bool, banner: String = "") -> GameTheme:
	var meta := {"festive": festive}
	if not banner.is_empty():
		meta["banner_pl"] = banner
	return GameTheme.with_metadata(GameTheme.WINTER, meta)


static func _pixels_of(img: Image, col: Color) -> int:
	var n := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y) == col:
				n += 1
	return n


## Zima i święta biorą kolory tylko z palet (dochodzi Palette.WINTER), także w klatce z saniami i lampkami.
func test_winter_art_uses_only_palette_colors() -> bool:
	var allowed := {}
	for c: Color in Palette.AGE_I + Palette.AGE_II + Palette.TITLE + Palette.UI + Palette.WINTER:
		allowed[c.to_rgba32()] = true
	var size := Vector2i(VIEW)
	for theme: GameTheme in [_winter(false), _winter(true)]:
		var layers := TitleArt.make_layers(size, theme)
		var images: Array[Image] = []
		for key: String in layers:
			images.append(layers[key] as Image)
		for t: int in [0, _first_bolt(), 1200, TitleArt.SLEIGH_FLIGHT_MS / 2]:
			images.append(TitleArt.make_frame(size, t, layers, theme))
		var bad := 0
		for img: Image in images:
			for y in img.get_height():
				for x in img.get_width():
					var c := img.get_pixel(x, y)
					if c.a != 0.0 and not allowed.has(c.to_rgba32()):
						bad += 1
		assert_eq(bad, 0, "piksele spoza palety (%s)" % theme.key())
	return true


func test_winter_art_is_deterministic() -> bool:
	for theme: GameTheme in [_winter(false), _winter(true)]:
		for v: Vector2 in [VIEW, TALL]:
			var a := TitleArt.make_frame(Vector2i(v), 2100, TitleArt.make_layers(Vector2i(v), theme), theme)
			var b := TitleArt.make_frame(Vector2i(v), 2100, TitleArt.make_layers(Vector2i(v), theme), theme)
			assert_true(a.get_data() == b.get_data(), "ten sam motyw i czas, ta sama klatka")
		var normal := TitleArt.make_image(Vector2i(VIEW))
		assert_true(TitleArt.make_image(Vector2i(VIEW), theme).get_data() != normal.get_data(), "zima wygląda inaczej")
	return true


## Zima bez świąt: oblężenie zostaje, ale bez piorunów; w scenie leży śnieg.
func test_winter_siege_has_snow_and_no_lightning() -> bool:
	var size := Vector2i(VIEW)
	var theme := _winter(false)
	var layers := TitleArt.make_layers(size, theme)
	assert_true(not layers.has("bolt0"), "bez warstw pioruna")
	assert_true(layers.has("catapult0") and layers.has("cloud0"), "oblężenie i chmury zostają")
	var frame := TitleArt.make_frame(size, _first_bolt(), layers, theme)
	assert_eq(_pixels_of(frame, Palette.TITLE_BOLT[1]), 0, "piorun nie bije")
	assert_true(_pixels_of(layers["scene"] as Image, Palette.SNOW[3]) > 200, "śnieg w scenie")
	assert_eq(_pixels_of(TitleArt.make_layers(size)["scene"] as Image, Palette.SNOW[3]), 0, "zwykła scena bez śniegu")
	return true


## Święta: spokojny gród bez oblężenia, z księżycem, choinką i lampkami.
func test_festive_scene_is_peaceful() -> bool:
	var size := Vector2i(VIEW)
	var theme := _winter(true)
	var layers := TitleArt.make_layers(size, theme)
	for key: String in ["catapult0", "soldier0_0_0", "cloud0", "bolt0", "blaze0"]:
		assert_true(not layers.has(key), "bez warstwy %s" % key)
	assert_true(layers.has("sleigh"), "sanie Mikołaja")
	var scene := layers["scene"] as Image
	assert_true(_pixels_of(scene, Palette.FIR[2]) > 10, "choinka w scenie")
	assert_true(_pixels_of(layers["sky"] as Image, Palette.MOON[1]) > 100, "księżyc na niebie")
	var a := TitleArt.make_frame(size, 0, layers, theme)
	var b := TitleArt.make_frame(size, TitleArt.LIGHTS_MS, layers, theme)
	var lit := 0
	for p: Vector2i in TitleArt.fairy_lights(size):
		assert_true(Rect2i(Vector2i.ZERO, size).has_point(p), "lampka na ekranie")
		if a.get_pixelv(p) != b.get_pixelv(p):
			lit += 1
	assert_true(lit > 0, "lampki mrugają")
	return true


## Sanie przelatują od prawej do lewej co SLEIGH_MS, poza przelotem ich nie ma.
func test_sleigh_flies_across_the_sky() -> bool:
	var size := Vector2i(VIEW)
	assert_eq(TitleArt.sleigh_at(size, TitleArt.SLEIGH_FLIGHT_MS + 10), TitleArt.NO_SHOT, "po przelocie znikają")
	var start := TitleArt.sleigh_at(size, 0)
	var mid := TitleArt.sleigh_at(size, TitleArt.SLEIGH_FLIGHT_MS / 2)
	var late := TitleArt.sleigh_at(size, TitleArt.SLEIGH_FLIGHT_MS - 10)
	assert_true(start.x >= size.x - 1, "start za prawą krawędzią")
	assert_true(mid.x < start.x and late.x < mid.x, "lecą w lewo")
	assert_true(late.x + TitleArt.SLEIGH.x <= 0 or late.x < 10, "kończą za lewą krawędzią")
	assert_true(mid.y > TitleArt.logo_rect(size.x).end.y - 30 and mid.y + TitleArt.SLEIGH.y < size.y / 2, "lecą wysoko")
	assert_eq(TitleArt.sleigh_at(size, TitleArt.SLEIGH_MS + 1234), TitleArt.sleigh_at(size, 1234), "co SLEIGH_MS")
	return true


## Padający śnieg: płatki w ekranie, opadają z czasem, ten sam czas daje te same płatki.
func test_snowflakes_fall() -> bool:
	var size := Vector2i(VIEW)
	var n := TitleArt.flake_count(size)
	assert_true(n > 40, "dość płatków")
	var moved := 0
	for k in n:
		var p := TitleArt.flake_at(size, k, 1000)
		assert_true(Rect2i(Vector2i(-2, -2), size + Vector2i(4, 4)).has_point(p), "płatek przy ekranie")
		assert_eq(p, TitleArt.flake_at(size, k, 1000), "deterministycznie")
		var q := TitleArt.flake_at(size, k, 1300)
		if q.y > p.y:
			moved += 1
	assert_true(moved > n / 2, "płatki opadają")
	return true


## Baner z panelu w warstwie logo, wyśrodkowany i w ekranie; zwykły motyw ma podtytuł.
func test_festive_banner_in_logo() -> bool:
	var size := Vector2i(VIEW)
	var a := TitleArt.make_layers(size, _winter(true, "Zima w grodzie"))["logo"] as Image
	var b := TitleArt.make_layers(size, _winter(true, "Mróz"))["logo"] as Image
	assert_true(a.get_data() != b.get_data(), "baner zmienia logo")
	var used := a.get_used_rect()
	assert_true(used.position.x >= Hud.CORNER_INSET and used.end.x <= size.x - Hud.CORNER_INSET, "logo i baner w ekranie")
	assert_true(_pixels_of(a, Palette.GOLD[1]) > 0, "baner w złocie")
	assert_eq(_pixels_of(TitleArt.make_layers(size)["logo"] as Image, Palette.GOLD[1]), 0, "zwykły bez banera")
	return true


func test_title_screen_rebuilds_on_theme_change() -> bool:
	var s := TitleScreen.new()
	assert_eq(s.theme.key(), GameTheme.current.key(), "start z motywem uruchomienia")
	assert_true(s.set_theme(_winter(true)), "nowy motyw: przebudowa")
	assert_true(not s.set_theme(_winter(true)), "ten sam motyw: bez przebudowy")
	assert_true(s.set_theme(GameTheme.new()), "powrót do zwykłego")
	s.free()
	return true


## Flagi po zamknięciu ekranu (#729): sygnał jest podpięty do metody ekranu, więc znika razem z nim
## (bez błędu „previously freed” przy odświeżeniu flag co 15 min); niepowodzenie wczytania nie zmienia motywu.
func test_flags_signal_dies_with_title_screen() -> bool:
	var net := SupabaseClient.new()
	var s := TitleScreen.new()
	s.theme = _winter(true)
	assert_true(not s.apply_flags(false, net), "nieudane wczytanie: motyw bez zmian")
	net.flags_loaded.connect(s.apply_flags.bind(net))
	assert_eq(net.flags_loaded.get_connections().size(), 1, "podpięte")
	s.free()
	assert_eq(net.flags_loaded.get_connections().size(), 0, "rozłączone razem z ekranem")
	net.free()
	return true
