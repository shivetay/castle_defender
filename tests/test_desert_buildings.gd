extends TestCase
## Budynki Saladyna i Al-Mansura (#1410, ADR 0250): sam wygląd, bez darni, śniegu i krzyży, oraz nazwy Kasba i Dom mądrości.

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
	assert_eq(VikingBuildingArt.style_of(Rulers.SALADYN), S.SALADYN, "Saladyn")
	assert_eq(VikingBuildingArt.style_of(Rulers.MANSUR), S.MANSUR, "Al-Mansur")
	for age in 6:
		assert_eq(DesertBuildingArt.is_own_age(S.SALADYN, age), age <= 2, "Saladyn, epoka %d" % age)
		assert_eq(DesertBuildingArt.is_own_age(S.MANSUR, age), age >= 3, "Al-Mansur, epoka %d" % age)
		assert_true(not DesertBuildingArt.is_own_age(S.NONE, age), "zwykły władca")
	return true


## Ten sam zamek wygląda u każdego tak samo, a rozmiar obrazu (obrys w kratkach) się nie zmienia.
func test_deterministic_and_same_size() -> bool:
	for ruler: String in Rulers.DESERT:
		for kind in BuildingTypes.count():
			for level: int in [5, 20]:
				var a := _image(ruler, kind, level)
				assert_eq(a.get_data(), _image(ruler, kind, level).get_data(), "%s %d: dwa razy to samo" % [ruler, kind])
				assert_eq(a.get_size(), _image(Rulers.DEFAULT, kind, level).get_size(), "%s %d: rozmiar" % [ruler, kind])
	return true


## Żadnej zielonej darni na piasku, także przy uszkodzeniach, w gruzie, na placu budowy i na podwórzu.
func test_no_turf() -> bool:
	var turf: Array[Color] = []
	for ramp: Array[Color] in [Palette.TURF, Palette.TURF_DARK, Palette.TURF_FRESH, Palette.TERRAIN_GRASS]:
		turf.append_array(ramp)
	for ruler: String in Rulers.DESERT:
		var tex := BuildingTextures.new().styled(ruler)
		for kind in BuildingTypes.count():
			if kind == K.TROPHY:
				continue
			for level: int in [0] + LEVELS:
				for state in (4 if level > 0 else 1):
					var img := tex.draw_building(kind, level, state).get_image()
					assert_true(not _has(img, turf), "%s %d, poziom %d, stan %d" % [ruler, kind, level, state])
				var yard := tex.ground(kind, level)
				if yard != null:
					assert_true(not _has(yard.get_image(), turf), "%s %d, podwórze" % [ruler, kind])
	return true


func test_walls_have_no_turf() -> bool:
	for ruler: String in Rulers.DESERT:
		for kind: int in [K.RAMPART, K.PALISADE]:
			for level: int in LEVELS:
				for mask in 16:
					assert_true(not _has(_image(ruler, kind, level, 0, false, mask), Palette.TURF + Palette.TURF_DARK),
							"%s %d, poziom %d, maska %d" % [ruler, kind, level, mask])
	return true


func test_no_snow() -> bool:
	for ruler: String in Rulers.DESERT:
		for kind in BuildingTypes.count():
			assert_eq(_image(ruler, kind, 5, 0, true).get_data(), _image(ruler, kind, 5).get_data(), "%s %d zimą" % [ruler, kind])
	return true


## Kasba ma inny rysunek na każdym poziomie epok władcy; poza nimi zwykły Dwór w glinie.
func test_kasba_levels() -> bool:
	for n in 2:
		var seen: Dictionary[int, int] = {}
		for level in range(1 + n * 15, 16 + n * 15):
			var h := hash(_image(Rulers.DESERT[n], K.MANOR, level).get_data())
			assert_true(not seen.has(h), "poziom %d jak %d" % [level, seen.get(h, 0)])
			seen[h] = level
	assert_true(DesertBuildingArt.draws(S.SALADYN, K.MANOR, 15, 0), "Saladyn, epoka III")
	assert_true(not DesertBuildingArt.draws(S.SALADYN, K.MANOR, 16, 0), "Saladyn, epoka IV")
	assert_true(not DesertBuildingArt.draws(S.MANSUR, K.GATE, 15, 0), "Al-Mansur, epoka III")
	assert_true(DesertBuildingArt.draws(S.MANSUR, K.GATE, 16, 0), "Al-Mansur, epoka IV")
	return true


## Dom mądrości nigdy nie bierze zwykłego rysunku Kapliczki i Kaplicy, bo ten ma krzyże.
func test_wisdom_house_is_always_own() -> bool:
	for style: int in DesertBuildingArt.STYLES:
		for level in range(1, 31):
			for state in 3:
				assert_true(DesertBuildingArt.draws(style as VikingBuildingArt.Style, K.CHAPEL, level, state), "poziom %d" % level)
	for ruler: String in Rulers.DESERT:
		for pair: Array in [[1, 2], [2, 3], [3, 4], [4, 5], [5, 6], [6, 7], [7, 8], [8, 9], [9, 10]]:
			assert_true(_image(ruler, K.CHAPEL, pair[0] as int).get_data() != _image(ruler, K.CHAPEL, pair[1] as int).get_data(),
					"%s, poziomy %s" % [ruler, pair])
	return true


## Gruz i plac budowy są zwykłe, tylko w kolorach pustyni.
func test_rubble_and_site() -> bool:
	for kind: int in DesertBuildingArt.OWN_KINDS + [K.CHAPEL]:
		assert_true(not DesertBuildingArt.draws(S.SALADYN, kind, 5, BuildingTypes.State.RUBBLE), "gruz %d" % kind)
		assert_true(not DesertBuildingArt.draws(S.SALADYN, kind, 0, 0), "plac %d" % kind)
	return true


func test_flags_and_doors() -> bool:
	for n in 2:
		var tex := BuildingTextures.new().styled(Rulers.DESERT[n])
		var level := 5 + n * 15
		var want := BuildingTextures.MANSUR_FLAG if n == 1 else BuildingTextures.SALADYN_FLAG
		for kind: int in [K.MANOR, K.KEEP, K.TANNERY]:
			var found := tex.flags(kind, level)
			assert_eq(found.size(), 1, "%d: jeden proporzec" % kind)
			for f: Vector4i in found:
				assert_eq(f.w, want, "%d: kolor władcy" % kind)
				assert_eq(tex.draw_building(kind, level).get_image().get_pixel(f.x, f.y), BuildingTextures.flag_color(f.w),
						"%d: łopotanie w kolorze płachty" % kind)
		for kind: int in [K.MANOR, K.KEEP, K.CHAPEL, K.GATE]:
			assert_true(BuildingTextures.find_door(tex.draw_building(kind, level).get_image()) != BuildingTextures.NO_DOOR, "%d: drzwi" % kind)
	return true


func test_names() -> bool:
	for ruler: String in Rulers.DESERT:
		UnitLook.own_ruler = ruler
		for level: int in [1, 6, 16, 30]:
			assert_eq(BuildingLook.own_name(K.MANOR, null, level), "Kasba", "poziom %d" % level)
			assert_eq(BuildingLook.own_name(K.CHAPEL, null, level), "Dom mądrości", "poziom %d" % level)
			assert_eq(BuildingLook.own_short(K.CHAPEL, level), "Mądrość", "skrót, poziom %d" % level)
		assert_eq(BuildingLook.own_full_name(K.CHAPEL, null, 5), "Dom mądrości (Kapliczka)", "epoka I")
		assert_eq(BuildingLook.own_full_name(K.CHAPEL, null, 6), "Dom mądrości (Kaplica)", "epoka II")
		assert_eq(BuildingLook.own_name(K.KEEP, null, 11), BuildingTypes.name_of(K.KEEP, null, 11), "inne budynki")
	UnitLook.own_ruler = ""
	return true


func test_name_widths() -> bool:
	UnitLook.own_ruler = Rulers.SALADYN
	for locale: String in ["pl", "en"]:
		Lang.load_translations()
		Lang.locale = locale
		var tile := BuildPanel.tile_rects(BuildPanel.grid_left(Hud.CORNER_INSET, BuildingTypes.Category.MILITARY), 320.0 - Hud.CORNER_INSET, 8)[0]
		for kind: int in BuildingLook.DESERT_NAMES:
			var w := PixelFont.text_width(BuildingLook.own_name(kind, null, 6))
			assert_true(w <= QueuePanel.TITLE_W, "%s, %d: nazwa w kolejce (%d px)" % [locale, kind, w])
			assert_true(BuildPanel.lock_fits(BuildPanel.tile_label(kind, 6), tile.size.x), "%s, %d: kafelek z kłódką" % [locale, kind])
	Lang.locale = "pl"
	UnitLook.own_ruler = ""
	return true
