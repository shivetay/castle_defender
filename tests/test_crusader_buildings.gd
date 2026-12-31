extends TestCase
## Budynki de Molaya i von Jungingena (#1432, ADR 0252): sam wygląd, bez darni i śniegu, Komandoria, krzyż na Kaplicy.

const K := BuildingTypes.Kind
const S := VikingBuildingArt.Style
const LEVELS: Array[int] = [1, 5, 6, 10, 11, 15, 16, 20, 21, 25, 26, 30]


func _image(ruler: String, kind: int, level: int, state: int = 0, winter: bool = false, mask: int = 0, vertical: bool = false) -> Image:
	var tex := BuildingTextures.new()
	tex.winter = winter
	return tex.styled(ruler).draw_building(kind, level, state, mask, vertical).get_image()


func _has(img: Image, colors: Array[Color]) -> bool:
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a == 1.0 and colors.has(img.get_pixel(x, y)):
				return true
	return false


func test_styles() -> bool:
	assert_eq(VikingBuildingArt.style_of(Rulers.MOLAY), S.MOLAY, "de Molay")
	assert_eq(VikingBuildingArt.style_of(Rulers.JUNGINGEN), S.JUNGINGEN, "von Jungingen")
	for age in Ages.COUNT:
		assert_eq(DesertBuildingArt.is_own_age(S.MOLAY, age), age <= 2, "de Molay, epoka %d" % age)
		assert_eq(DesertBuildingArt.is_own_age(S.JUNGINGEN, age), age >= 3, "von Jungingen, epoka %d" % age)
	for style: S in CrusaderBuildingArt.STYLES:
		assert_true(DesertBuildingArt.is_sandy(style) and not DesertBuildingArt.is_desert(style), "kolory pustyni bez płaskich dachów")
	return true


## Ten sam zamek wygląda u każdego tak samo, a rozmiar obrazu (obrys w kratkach) się nie zmienia.
func test_deterministic_and_same_size() -> bool:
	for ruler in Rulers.CRUSADERS:
		for kind in BuildingTypes.count():
			for level: int in [5, 20]:
				for vertical: bool in ([false, true] if kind == K.GATE else [false]):
					var a := _image(ruler, kind, level, 0, false, 0, vertical)
					assert_eq(a.get_data(), _image(ruler, kind, level, 0, false, 0, vertical).get_data(), "%s %d: dwa razy to samo" % [ruler, kind])
					assert_eq(a.get_size(), _image(Rulers.DEFAULT, kind, level, 0, false, 0, vertical).get_size(), "%s %d: rozmiar" % [ruler, kind])
	return true


## Żadnej zielonej darni na piasku, także przy uszkodzeniach, w gruzie, na placu budowy, na podwórzu i na murach.
func test_no_turf() -> bool:
	var turf: Array[Color] = []
	for ramp: Array[Color] in [Palette.TURF, Palette.TURF_DARK, Palette.TURF_FRESH, Palette.TERRAIN_GRASS]:
		turf.append_array(ramp)
	for ruler in Rulers.CRUSADERS:
		var tex := BuildingTextures.new().styled(ruler)
		for kind in BuildingTypes.count():
			if kind == K.TROPHY:
				continue
			for level: int in [0] + LEVELS:
				for state in (4 if level > 0 else 1):
					for mask: int in (range(16) if BuildingTypes.is_wall_line(kind) else [0]):
						assert_true(not _has(tex.draw_building(kind, level, state, mask).get_image(), turf),
								"%s %d, poziom %d, stan %d, maska %d" % [ruler, kind, level, state, mask])
				var yard := tex.ground(kind, level)
				if yard != null:
					assert_true(not _has(yard.get_image(), turf), "%s %d, podwórze" % [ruler, kind])
	return true


## Ostrokół z pni palmowych: bez zwykłego jasnego drewna, które ma Kasztelan.
func test_palm_palisade() -> bool:
	var timber := Palette.TIMBER.slice(1)
	for level in range(1, 6):
		assert_true(_has(_image(Rulers.DEFAULT, K.PALISADE, level), timber), "%d: zwykłe drewno Kasztelana" % level)
		for ruler in Rulers.CRUSADERS:
			var img := _image(ruler, K.PALISADE, level)
			assert_true(_has(img, Palette.PALM_TIMBER) and not _has(img, timber), "%s %d: pnie palm" % [ruler, level])
	return true


func test_no_snow() -> bool:
	for ruler in Rulers.CRUSADERS:
		for kind in BuildingTypes.count():
			assert_eq(_image(ruler, kind, 5, 0, true).get_data(), _image(ruler, kind, 5).get_data(), "%s %d zimą" % [ruler, kind])
	return true


## Komandoria ma inny rysunek na każdym poziomie epok władcy; poza nimi zwykły Dwór w kolorach pustyni.
func test_commandery_levels() -> bool:
	for n in 2:
		var seen: Dictionary[int, int] = {}
		for level in range(1 + n * 15, 16 + n * 15):
			var h := hash(_image(Rulers.CRUSADERS[n], K.MANOR, level).get_data())
			assert_true(not seen.has(h), "poziom %d jak %d" % [level, seen.get(h, 0)])
			seen[h] = level
	for kind: int in CrusaderBuildingArt.OWN_KINDS:
		assert_true(CrusaderBuildingArt.draws(S.MOLAY, kind, 15, 0) and not CrusaderBuildingArt.draws(S.MOLAY, kind, 16, 0), "de Molay %d" % kind)
		assert_true(CrusaderBuildingArt.draws(S.JUNGINGEN, kind, 16, 0) and not CrusaderBuildingArt.draws(S.JUNGINGEN, kind, 15, 0), "von Jungingen %d" % kind)
		assert_true(not CrusaderBuildingArt.draws(S.MOLAY, kind, 5, BuildingTypes.State.RUBBLE), "gruz %d" % kind)
		assert_true(not CrusaderBuildingArt.draws(S.MOLAY, kind, 0, 0), "plac %d" % kind)
	return true


## Donżon, brama i Kapliczka de Molaya rosną z każdym poziomem epoki I.
func test_levels_differ() -> bool:
	for kind: int in [K.KEEP, K.GATE, K.CHAPEL]:
		for level in range(1, 5):
			assert_true(_image(Rulers.MOLAY, kind, level).get_data() != _image(Rulers.MOLAY, kind, level + 1).get_data(),
					"%d: poziomy %d i %d" % [kind, level, level + 1])
	return true


## Krzyż na szczycie Kapliczki i Kaplicy jest biały, nigdy czerwony o prostych ramionach.
func test_chapel_cross() -> bool:
	for n in 2:
		for level: int in [1 + n * 15, 10 + n * 15]:
			var img := _image(Rulers.CRUSADERS[n], K.CHAPEL, level)
			for at: Vector2i in [Vector2i(3, 0), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)]:
				assert_eq(img.get_pixelv(at), Palette.INK, "poziom %d, piksel %s" % [level, at])
		for level in range(1, 31):
			assert_true(not _has(_image(Rulers.CRUSADERS[n], K.CHAPEL, level), [Palette.ACCENT] as Array[Color]), "poziom %d bez czerwieni" % level)
	return true


## Biały proporzec z czarnym znakiem zakonu; łopotanie ma te same kolory co płachta.
func test_flags_and_doors() -> bool:
	for n in 2:
		var tex := BuildingTextures.new().styled(Rulers.CRUSADERS[n])
		var level := 5 + n * 15
		var want := BuildingTextures.JUNGINGEN_FLAG if n == 1 else BuildingTextures.MOLAY_FLAG
		for kind: int in [K.MANOR, K.KEEP, K.TANNERY]:
			var found := tex.flags(kind, level)
			assert_eq(found.size(), 1, "%d: jeden proporzec" % kind)
			var img := tex.draw_building(kind, level).get_image()
			for f: Vector4i in found:
				assert_eq(f.w, want, "%d: kolor władcy" % kind)
				assert_eq(img.get_pixel(f.x, f.y), BuildingTextures.flag_color(f.w), "%d: górny rząd" % kind)
				assert_eq(img.get_pixel(f.x, f.y + 1), BuildingTextures.flag_low(f.w), "%d: dolny rząd" % kind)
				assert_eq(img.get_pixel(f.x + f.z, f.y + 1), Palette.SHADOW, "%d: czarny znak" % kind)
		for kind: int in CrusaderBuildingArt.OWN_KINDS:
			assert_true(BuildingTextures.find_door(tex.draw_building(kind, level).get_image()) != BuildingTextures.NO_DOOR, "%d: drzwi" % kind)
	assert_eq(BuildingTextures.flag_low(2), Palette.BUILDING_FLAGS[2], "zwykły proporzec bez znaku")
	return true


## Dwór to u obu Komandoria, a Kapliczka i Kaplica zostają przy nazwie; nazwa mieści się w kolejce i na kafelku.
func test_names() -> bool:
	Lang.load_translations()
	for ruler in Rulers.CRUSADERS:
		UnitLook.own_ruler = ruler
		for level: int in [1, 6, 16, 30]:
			assert_eq(BuildingLook.own_full_name(K.MANOR, null, level), "Komandoria (Dwór)", "poziom %d" % level)
			for kind: int in [K.CHAPEL, K.KEEP]:
				assert_eq(BuildingLook.own_name(kind, null, level), BuildingTypes.name_of(kind, null, level), "%d bez zmian" % kind)
		for locale: String in ["pl", "en"]:
			Lang.locale = locale
			var tile := BuildPanel.tile_rects(BuildPanel.grid_left(Hud.CORNER_INSET, BuildingTypes.Category.MILITARY), 320.0 - Hud.CORNER_INSET, 8)[0]
			var w := PixelFont.text_width(BuildingLook.own_name(K.MANOR))
			assert_true(w <= QueuePanel.TITLE_W, "%s: nazwa w kolejce (%d px)" % [locale, w])
			assert_true(BuildPanel.lock_fits(BuildPanel.tile_label(K.MANOR, 6), tile.size.x), "%s: kafelek z kłódką" % locale)
		Lang.locale = "pl"
	UnitLook.own_ruler = ""
	return true
