extends TestCase
## Budynki Jana III (#1356, ADR 0238): akcenty w epokach I–III, własny styl w IV–VI (czerwone dachówki, Pałac i barokowa
## Kaplica), ten sam obrys i obraz dla tych samych danych, zima, tarcze na murach i nazwa „Pałac”.

const K := BuildingTypes.Kind
const V := VikingBuildingArt.Style
const INTACT := BuildingTypes.State.INTACT
const HOUSES: Array[int] = [K.LUMBER_HUT, K.TANNERY, K.STABLE, K.TOWER, K.FORGE, K.HUNTER]
## Karmazyn Jana w Palette.BUILDING_FLAGS.
const CRIMSON := 2


func _img(kind: int, level: int, style: V, state: int = INTACT, snowy: bool = false) -> Image:
	return BuildingArt.make_image(kind, BuildingTextures.art_level(level, kind), state, 0, false, 0, Vector2i.ZERO, style, snowy)


func _changed(a: Image, b: Image) -> int:
	var out := 0
	for y in a.get_height():
		for x in a.get_width():
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				out += 1
	return out


func test_same_input_same_image_and_size() -> bool:
	for kind: int in VikingBuildingArt.OWN_KINDS + HOUSES:
		for level: int in range(1, 31):
			var own := _img(kind, level, V.JAN)
			var where := "rodzaj %d, poziom %d" % [kind, level]
			assert_eq(own.get_data(), _img(kind, level, V.JAN).get_data(), where + ": ten sam obraz")
			assert_eq(own.get_size(), _img(kind, level, V.NONE).get_size(), where + ": ten sam rozmiar")
	return true


## W epokach I–III pod proporcami i tarczami zostaje zwykły budynek o tej samej sylwetce; Kaplica nie ma dodatków.
func test_early_ages_get_accents() -> bool:
	for kind: int in VikingBuildingArt.OWN_KINDS:
		if kind == K.CHAPEL:
			continue
		for level: int in [5, 10, 15]:
			var own := _img(kind, level, V.JAN)
			var changed := _changed(own, _img(kind, level, V.NONE))
			assert_true(changed >= 4 and changed * 3 < own.get_width() * own.get_height(),
					"rodzaj %d, poziom %d: %d px" % [kind, level, changed])
			assert_eq(own.get_used_rect(), _img(kind, level, V.NONE).get_used_rect(), "rodzaj %d, poziom %d: sylwetka" % [kind, level])
	return true


## W epokach IV–VI każdy budynek ma własny wygląd, a Pałac inny na każdym poziomie 16–30.
func test_own_style_and_levels() -> bool:
	for kind: int in VikingBuildingArt.OWN_KINDS + HOUSES:
		for level: int in [20, 25, 30]:
			var own := _img(kind, level, V.JAN).get_data()
			for other: V in [V.NONE, V.JARL, V.MIESZKO]:
				assert_true(own != _img(kind, level, other).get_data(), "rodzaj %d, poziom %d: inny niż styl %d" % [kind, level, other])
	for a: int in range(16, 31):
		for b: int in range(16, a):
			assert_true(_img(K.MANOR, a, V.JAN).get_data() != _img(K.MANOR, b, V.JAN).get_data(), "Pałac %d i %d" % [a, b])
	return true


## Pola i mury, plac budowy i gruz zostają zwykłe.
func test_plain_buildings_stay() -> bool:
	for kind: int in [K.FARM, K.WELL, K.RAMPART, K.PALISADE, K.MARKET]:
		assert_eq(_img(kind, 20, V.JAN).get_data(), _img(kind, 20, V.NONE).get_data(), "rodzaj %d bez zmian" % kind)
	for kind: int in VikingBuildingArt.OWN_KINDS:
		assert_eq(_img(kind, 0, V.JAN).get_data(), _img(kind, 0, V.NONE).get_data(), "rodzaj %d: plac budowy" % kind)
		assert_eq(_img(kind, 20, V.JAN, BuildingTypes.State.RUBBLE).get_data(),
				_img(kind, 20, V.NONE, BuildingTypes.State.RUBBLE).get_data(), "rodzaj %d: gruz" % kind)
	return true


func test_winter_keeps_outline() -> bool:
	var tex := BuildingTextures.new()
	var own := tex.styled(Rulers.JAN)
	assert_true(own != tex and own == tex.styled(Rulers.JAN), "jeden cache na styl")
	for level: int in [5, 15, 20, 25, 30]:
		for kind: int in VikingBuildingArt.OWN_KINDS + HOUSES:
			tex.winter = false
			tex.styled(Rulers.JAN)
			var summer := own.draw_building(kind, level).get_image()
			tex.winter = true
			tex.styled(Rulers.JAN)
			var winter := own.draw_building(kind, level).get_image()
			assert_true(summer.get_data() != winter.get_data(), "rodzaj %d, poziom %d: śnieg" % [kind, level])
			for y in summer.get_height():
				for x in summer.get_width():
					assert_eq(summer.get_pixel(x, y).a, winter.get_pixel(x, y).a, "zima bez zmiany sylwetki")
	return true


## Proporce i drzwi jak w zwykłym budynku, tylko w karmazynie; Pałac ma jeden proporzec od poziomu 5 epoki. Tarcze
## nie udają proporca.
func test_flags_and_doors() -> bool:
	var plain := BuildingTextures.new()
	var tex := plain.styled(Rulers.JAN)
	for level: int in [5, 10, 15, 20, 25, 30]:
		for kind: int in [K.MANOR, K.KEEP, K.BARRACKS, K.GATE, K.CHAPEL, K.STABLE, K.LUMBER_HUT]:
			var where := "rodzaj %d, poziom %d" % [kind, level]
			var flags := tex.flags(kind, level)
			if level > 15 and kind == K.MANOR:
				assert_eq(flags.size(), 1, where + ": jeden proporzec")
				assert_true(tex.door(kind, level) != BuildingTextures.NO_DOOR, where + ": drzwi")
			elif level > 15 and kind == K.CHAPEL:
				assert_eq(flags.size(), 0, where + ": bez proporca")
			else:
				assert_eq(flags.size(), plain.flags(kind, level).size(), where + ": tyle proporców co zwykle")
				assert_eq(tex.door(kind, level), plain.door(kind, level), where + ": drzwi bez zmian")
			for f: Vector4i in flags:
				assert_eq(f.w, CRIMSON, where + ": karmazyn")
	return true


## Lampki świąteczne Pałacu wiszą pod okapem, nie na wieżach.
func test_palace_lights_under_eave() -> bool:
	for level: int in [16, 20, 25, 30]:
		var img := _img(K.MANOR, level, V.JAN)
		var lights := FairyLights.detect(img, K.MANOR, true, BuildingTextures.find_door(img))
		assert_true(lights.size() >= 3, "poziom %d: %d lampek" % [level, lights.size()])
		for l in lights:
			assert_eq(l.y, lights[0].y, "poziom %d: jedna linia okapu" % level)
	return true


func test_wall_shields() -> bool:
	var own := VikingBuildingArt.shield_for(V.JAN, K.RAMPART, 1, INTACT, Vector2i(4, 4))
	assert_true(own != null and own != VikingBuildingArt.shield_for(V.MIESZKO, K.RAMPART, 1, INTACT, Vector2i(4, 4)), "własna tarcza")
	assert_true(VikingBuildingArt.shield_for(V.JAN, K.PALISADE, 21, INTACT, Vector2i(4, 4)) != null, "mur")
	var g := BuildGrid.new(TerrainMap.generate(1337))
	var id := g.place_outline(Rect2i(20, 20, 1, 1), K.RAMPART, 1)
	g.ruler = Rulers.JAN
	assert_eq(CastleView.drawing_of(g, BuildingTextures.new(), id).body.size(), 2, "wał z tarczą")
	return true


func test_names() -> bool:
	UnitLook.own_ruler = Rulers.JAN
	for level: int in [0, 5, 16, 30]:
		assert_eq(BuildingLook.own_name(K.MANOR, null, level), "Pałac", "poziom %d" % level)
		assert_eq(BuildingLook.own_full_name(K.MANOR, null, level), "Pałac (Dwór)", "karta, poziom %d" % level)
	assert_eq(BuildingLook.own_name(K.CHAPEL, null, 16), BuildingTypes.name_of(K.CHAPEL, null, 16), "Kaplica bez zmian")
	assert_eq(BuildingTypes.name_of(K.MANOR), "Dwór", "warunki budowy zostają przy Dworze")
	Lang.load_translations()
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		var w := PixelFont.text_width(BuildingLook.own_name(K.MANOR))
		var tile := BuildPanel.tile_rects(BuildPanel.grid_left(Hud.CORNER_INSET, BuildingTypes.Category.MILITARY), 320.0 - Hud.CORNER_INSET, 8)[0]
		assert_true(w <= QueuePanel.TITLE_W and w + BuildPanel.LOCK_W <= tile.size.x, "%s: kolejka i kafelek (%d px)" % [locale, w])
	Lang.locale = "pl"
	UnitLook.own_ruler = ""
	return true
