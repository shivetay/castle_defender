extends TestCase
## Budynki Mieszka I (#1355, ADR 0238): własny styl w epokach I–III, akcenty w IV–VI, ten sam obrys i obraz dla tych
## samych danych, zima, biało-czerwone tarcze na murach i nazwa „Palatium”.

const K := BuildingTypes.Kind
const V := VikingBuildingArt.Style
const INTACT := BuildingTypes.State.INTACT
const HOUSES: Array[int] = [K.LUMBER_HUT, K.TANNERY, K.STABLE, K.TOWER]


func _img(kind: int, level: int, style: V, state: int = INTACT, snowy: bool = false) -> Image:
	return BuildingArt.make_image(kind, BuildingTextures.art_level(level, kind), state, 0, false, 0, Vector2i.ZERO, style, snowy)


func test_same_input_same_image_and_size() -> bool:
	for kind: int in VikingBuildingArt.OWN_KINDS + HOUSES:
		for level: int in range(1, 31):
			var own := _img(kind, level, V.MIESZKO)
			var where := "rodzaj %d, poziom %d" % [kind, level]
			assert_eq(own.get_data(), _img(kind, level, V.MIESZKO).get_data(), where + ": ten sam obraz")
			assert_eq(own.get_size(), _img(kind, level, V.NONE).get_size(), where + ": ten sam rozmiar")
	return true


## W epokach I–III inny niż zwykły i niż wiking, na każdym poziomie Palatium i Kapliczki coś się zmienia.
func test_own_style_and_levels() -> bool:
	for kind: int in VikingBuildingArt.OWN_KINDS:
		for level: int in [5, 10, 15]:
			var own := _img(kind, level, V.MIESZKO).get_data()
			for other: V in [V.NONE, V.JARL, V.KONUNG]:
				assert_true(own != _img(kind, level, other).get_data(), "rodzaj %d, poziom %d: inny niż styl %d" % [kind, level, other])
	for level: int in range(2, 16):
		assert_true(_img(K.MANOR, level, V.MIESZKO).get_data() != _img(K.MANOR, level - 1, V.MIESZKO).get_data(), "Palatium %d" % level)
	for level: int in range(2, 11):
		assert_true(_img(K.CHAPEL, level, V.MIESZKO).get_data() != _img(K.CHAPEL, level - 1, V.MIESZKO).get_data(), "Kapliczka %d" % level)
	return true


## Pola i mury, plac budowy i gruz zostają zwykłe.
func test_plain_buildings_stay() -> bool:
	for kind: int in [K.FARM, K.WELL, K.RAMPART, K.PALISADE, K.MARKET]:
		assert_eq(_img(kind, 5, V.MIESZKO).get_data(), _img(kind, 5, V.NONE).get_data(), "rodzaj %d bez zmian" % kind)
	for kind: int in VikingBuildingArt.OWN_KINDS:
		assert_eq(_img(kind, 0, V.MIESZKO).get_data(), _img(kind, 0, V.NONE).get_data(), "rodzaj %d: plac budowy" % kind)
		assert_eq(_img(kind, 5, V.MIESZKO, BuildingTypes.State.RUBBLE).get_data(),
				_img(kind, 5, V.NONE, BuildingTypes.State.RUBBLE).get_data(), "rodzaj %d: gruz" % kind)
	return true


## Epoki IV–VI: pod akcentami zostaje zwykły budynek.
func test_late_ages_get_accents() -> bool:
	for kind: int in VikingBuildingArt.OWN_KINDS:
		for level: int in [16, 21, 26]:
			var own := _img(kind, level, V.MIESZKO)
			var plain := _img(kind, level, V.NONE)
			var changed := 0
			for y in own.get_height():
				for x in own.get_width():
					if own.get_pixel(x, y) != plain.get_pixel(x, y):
						changed += 1
			assert_true(changed >= 4 and changed * 2 < own.get_width() * own.get_height(), "rodzaj %d, poziom %d: %d px" % [kind, level, changed])
	return true


func test_winter_keeps_outline() -> bool:
	var tex := BuildingTextures.new()
	var own := tex.styled(Rulers.MIESZKO)
	assert_true(own != tex and own == tex.styled(Rulers.MIESZKO), "jeden cache na styl")
	for level: int in [5, 10, 15]:
		for kind: int in VikingBuildingArt.OWN_KINDS:
			tex.winter = false
			tex.styled(Rulers.MIESZKO)
			var summer := own.draw_building(kind, level).get_image()
			tex.winter = true
			tex.styled(Rulers.MIESZKO)
			var winter := own.draw_building(kind, level).get_image()
			assert_true(summer.get_data() != winter.get_data(), "rodzaj %d, poziom %d: śnieg" % [kind, level])
			for y in summer.get_height():
				for x in summer.get_width():
					assert_eq(summer.get_pixel(x, y).a, winter.get_pixel(x, y).a, "zima bez zmiany sylwetki")
	return true


## Jeden czerwony proporzec i drzwi do pochodni; tarcze i czerwone znaki nie udają proporca.
func test_flags_and_doors() -> bool:
	var tex := BuildingTextures.new().styled(Rulers.MIESZKO)
	for level: int in [5, 10, 15]:
		for kind: int in [K.MANOR, K.KEEP, K.BARRACKS]:
			var flags := tex.flags(kind, level)
			assert_eq(flags.size(), 1, "rodzaj %d, poziom %d: jeden proporzec" % [kind, level])
			for f: Vector4i in flags:
				assert_eq(f.w, 0, "czerwony")
			assert_true(tex.door(kind, level) != BuildingTextures.NO_DOOR, "rodzaj %d, poziom %d: drzwi" % [kind, level])
		for kind: int in [K.GATE, K.CHAPEL]:
			assert_eq(tex.flags(kind, level).size(), 0, "rodzaj %d, poziom %d: bez proporca" % [kind, level])
	return true


## Tarcze co tyle samo kratek co u wikinga, w innych kolorach; warstwa bierze styl z władcy zamku, więc rywal widzi to samo.
func test_wall_shields() -> bool:
	var own := VikingBuildingArt.shield_for(V.MIESZKO, K.RAMPART, 1, INTACT, Vector2i(4, 4))
	assert_true(own != null and own != VikingBuildingArt.shield_for(V.JARL, K.RAMPART, 1, INTACT, Vector2i(4, 4)), "własna tarcza")
	assert_eq(VikingBuildingArt.shield_for(V.MIESZKO, K.RAMPART, 1, INTACT, Vector2i(5, 4)), null, "co druga kratka")
	assert_true(VikingBuildingArt.shield_for(V.MIESZKO, K.PALISADE, 11, INTACT, Vector2i(4, 4)) != null, "mur")
	var g := BuildGrid.new(TerrainMap.generate(1337))
	var id := g.place_outline(Rect2i(20, 20, 1, 1), K.RAMPART, 1)
	g.ruler = Rulers.MIESZKO
	assert_eq(CastleView.drawing_of(g, BuildingTextures.new(), id).body.size(), 2, "wał z tarczą")
	return true


func test_names() -> bool:
	UnitLook.own_ruler = Rulers.MIESZKO
	for level: int in [0, 5, 11, 26]:
		assert_eq(BuildingLook.own_name(K.MANOR, null, level), "Palatium", "poziom %d" % level)
		assert_eq(BuildingLook.own_full_name(K.MANOR, null, level), "Palatium (Dwór)", "karta, poziom %d" % level)
	assert_eq(BuildingLook.own_name(K.CHAPEL, null, 1), BuildingTypes.name_of(K.CHAPEL, null, 1), "Kapliczka bez zmian")
	assert_eq(BuildingTypes.name_of(K.MANOR), "Dwór", "warunki budowy zostają przy Dworze")
	UnitLook.own_ruler = Rulers.JAN
	assert_eq(BuildingLook.own_name(K.MANOR), "Pałac", "nazwa Mieszka nie przechodzi na Jana")
	UnitLook.own_ruler = Rulers.MIESZKO
	Lang.load_translations()
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		var w := PixelFont.text_width(BuildingLook.own_name(K.MANOR))
		var tile := BuildPanel.tile_rects(BuildPanel.grid_left(Hud.CORNER_INSET, BuildingTypes.Category.MILITARY), 320.0 - Hud.CORNER_INSET, 8)[0]
		assert_true(w <= QueuePanel.TITLE_W and w + BuildPanel.LOCK_W <= tile.size.x, "%s: kolejka i kafelek (%d px)" % [locale, w])
	Lang.locale = "pl"
	UnitLook.own_ruler = ""
	return true
