extends TestCase
## Budynki wikinga w epokach I–III (#1215, ADR 0192): styl z władcy zamku, te same obrazy dla tych samych danych, ten sam
## rozmiar, zima, zniszczenia, tarcze na murach i nazwy „Długi dom” oraz „Kamień runiczny”.

const K := BuildingTypes.Kind
const V := VikingBuildingArt.Style
const INTACT := BuildingTypes.State.INTACT


func _img(kind: int, level: int, style: V, state: int = INTACT, snowy: bool = false) -> Image:
	return BuildingArt.make_image(kind, BuildingTextures.art_level(level, kind), state, 0, false, 0, Vector2i.ZERO, style, snowy)


func test_same_input_same_image_and_size() -> bool:
	for kind: int in VikingBuildingArt.OWN_KINDS + ([K.LUMBER_HUT, K.TANNERY, K.STABLE, K.TOWER] as Array[int]):
		for level: int in [1, 3, 5, 6, 10, 11, 15]:
			var jarl := _img(kind, level, V.JARL)
			assert_eq(jarl.get_data(), _img(kind, level, V.JARL).get_data(), "rodzaj %d, poziom %d: ten sam obraz" % [kind, level])
			assert_eq(jarl.get_size(), _img(kind, level, V.NONE).get_size(), "rodzaj %d, poziom %d: ten sam rozmiar" % [kind, level])
	return true


## Jarl i Konung różnią się tylko kolorem tarcz i proporców, a obaj od zwykłego budynku.
func test_style_differs_only_in_colors() -> bool:
	for kind: int in VikingBuildingArt.OWN_KINDS:
		for level: int in [5, 10, 15]:
			var jarl := _img(kind, level, V.JARL)
			var konung := _img(kind, level, V.KONUNG)
			assert_true(jarl.get_data() != _img(kind, level, V.NONE).get_data(), "rodzaj %d: inny niż zwykły" % kind)
			assert_true(jarl.get_data() != konung.get_data(), "rodzaj %d: inne kolory władców" % kind)
			for y in jarl.get_height():
				for x in jarl.get_width():
					assert_eq(jarl.get_pixel(x, y).a, konung.get_pixel(x, y).a, "rodzaj %d: ta sama sylwetka" % kind)
	return true


## Pola, kopalnie i mury, plac budowy, gruz i epoki IV–VI zostają zwykłe.
func test_plain_buildings_stay() -> bool:
	for kind: int in VikingBuildingArt.PLAIN_KINDS:
		if kind != K.TROPHY:
			assert_eq(_img(kind, 5, V.JARL).get_data(), _img(kind, 5, V.NONE).get_data(), "rodzaj %d bez zmian" % kind)
	for kind: int in VikingBuildingArt.OWN_KINDS:
		for level: int in [0, 16, 21, 26]:
			assert_eq(_img(kind, level, V.JARL).get_data(), _img(kind, level, V.NONE).get_data(), "rodzaj %d, poziom %d" % [kind, level])
		assert_eq(_img(kind, 5, V.JARL, BuildingTypes.State.RUBBLE).get_data(),
				_img(kind, 5, V.NONE, BuildingTypes.State.RUBBLE).get_data(), "rodzaj %d: gruz" % kind)
		assert_true(_img(kind, 5, V.JARL, BuildingTypes.State.BREACHED).get_data() != _img(kind, 5, V.JARL).get_data(),
				"rodzaj %d: wyrwa" % kind)
	return true


func test_textures_follow_ruler_and_winter() -> bool:
	var plain := BuildingTextures.new()
	assert_eq(plain.styled(""), plain, "zwykły zamek")
	assert_eq(plain.styled(Rulers.SEASONAL[0]), plain, "władca sezonowy")
	var jarl := plain.styled(Rulers.JARL)
	assert_true(jarl != plain and jarl == plain.styled(Rulers.JARL), "jeden cache na styl")
	assert_true(plain.styled(Rulers.KONUNG) != jarl, "Konung osobno")
	var summer := jarl.draw_building(K.MANOR, 5).get_image()
	plain.winter = true
	assert_true(plain.styled(Rulers.JARL).winter, "zima przechodzi na styl")
	var winter := jarl.draw_building(K.MANOR, 5).get_image()
	assert_true(summer.get_data() != winter.get_data(), "śnieg")
	for y in summer.get_height():
		for x in summer.get_width():
			assert_eq(summer.get_pixel(x, y).a, winter.get_pixel(x, y).a, "zima bez zmiany sylwetki")
	return true


## Proporce i drzwi dalej się wykrywają (łopotanie, pochodnie), a tarcza nie udaje proporca.
func test_flags_and_doors() -> bool:
	for ruler: String in Rulers.VIKINGS:
		var tex := BuildingTextures.new().styled(ruler)
		var want := 0 if ruler == Rulers.JARL else 1
		for level: int in [5, 10, 15]:
			for kind: int in [K.MANOR, K.KEEP, K.BARRACKS]:
				var flags := tex.flags(kind, level)
				assert_eq(flags.size(), 1, "%s, rodzaj %d, poziom %d: jeden proporzec" % [ruler, kind, level])
				for f: Vector4i in flags:
					assert_eq(f.w, want, "%s: kolor proporca" % ruler)
				assert_true(tex.door(kind, level) != BuildingTextures.NO_DOOR, "%s, rodzaj %d, poziom %d: drzwi" % [ruler, kind, level])
			assert_eq(tex.flags(K.GATE, level).size(), 0, "%s, poziom %d: tarcze bramy to nie proporce" % [ruler, level])
	return true


func test_wall_shields() -> bool:
	var shown := func(kind: int, level: int, state: int, cell: Vector2i) -> bool:
		return VikingBuildingArt.shield_for(V.JARL, kind, level, state, cell) != null
	assert_true(shown.call(K.RAMPART, 1, INTACT, Vector2i(4, 4)) and shown.call(K.RAMPART, 1, INTACT, Vector2i(6, 4)), "co druga")
	assert_true(not shown.call(K.RAMPART, 1, INTACT, Vector2i(5, 4)), "kratka bez tarczy")
	assert_true(shown.call(K.PALISADE, 11, INTACT, Vector2i(4, 4)) and not shown.call(K.PALISADE, 11, INTACT, Vector2i(6, 4)), "mur: co czwarta")
	assert_true(not shown.call(K.RAMPART, 1, BuildingTypes.State.BREACHED, Vector2i(4, 4)), "wyrwa bez tarczy")
	assert_true(not shown.call(K.RAMPART, 16, INTACT, Vector2i(4, 4)), "epoka IV czeka na #1216")
	assert_eq(VikingBuildingArt.shield_for(V.NONE, K.RAMPART, 1, INTACT, Vector2i(4, 4)), null, "zwykły zamek")
	return true


## Warstwa zamku rysuje styl właściciela i odświeża się po zmianie władcy.
func test_castle_layer_uses_owner() -> bool:
	var g := BuildGrid.new(TerrainMap.generate(1337))
	var id := g.place_outline(Rect2i(20, 20, 1, 1), K.RAMPART, 1)
	var tex := BuildingTextures.new()
	var layer := CastleLayer.new()
	var under: Dictionary[Texture2D, Vector2i] = {}
	layer.show_castle(g, tex, under)
	assert_eq(CastleView.drawing_of(g, tex, id).body.size(), 1, "sam wał")
	g.ruler = Rulers.JARL
	assert_true(layer.show_castle(g, tex, under), "nowy władca")
	assert_eq(CastleView.drawing_of(g, tex, id).body.size(), 2, "wał z tarczą")
	layer.free()
	return true


func test_names() -> bool:
	for ruler: String in Rulers.VIKINGS:
		UnitLook.own_ruler = ruler
		for level: int in [0, 5, 11, 26]:
			assert_eq(BuildingLook.own_name(K.MANOR, null, level), "Długi dom", "poziom %d" % level)
			assert_eq(BuildingLook.own_full_name(K.MANOR, null, level), "Długi dom (Dwór)", "karta, poziom %d" % level)
		assert_eq(BuildingLook.own_full_name(K.CHAPEL, null, 5), "Kamień runiczny (Kapliczka)", "epoka I")
		assert_eq(BuildingLook.own_name(K.CHAPEL, null, 6), "Kaplica", "epoka II")
		assert_eq(BuildingLook.own_short(K.CHAPEL, 1), "Runy", "skrót na kafelek")
		assert_eq(BuildingLook.own_short(K.KEEP), BuildingTypes.short_name_of(K.KEEP), "inne budynki")
	UnitLook.own_ruler = Rulers.JARL
	assert_eq(BuildingTypes.name_of(K.MANOR), "Dwór", "warunki i cudze zamki zostają przy Dworze")
	UnitLook.own_ruler = Rulers.DEFAULT
	for kind in BuildingTypes.count():
		assert_eq(BuildingLook.own_full_name(kind, null, 11), BuildingTypes.name_of(kind, null, 11), "zwykła nazwa")
		assert_eq(BuildingLook.own_short(kind, 11), BuildingTypes.short_name_of(kind, 11), "zwykły skrót")
	UnitLook.own_ruler = ""
	return true


func test_name_widths() -> bool:
	for locale: String in ["pl", "en"]:
		Lang.load_translations()
		Lang.locale = locale
		for kind: int in BuildingLook.VIKING_NAMES:
			var w := PixelFont.text_width(Lang.t(BuildingLook.VIKING_NAMES[kind]))
			assert_true(w <= QueuePanel.TITLE_W, "%s: %s w kolejce (%d px)" % [locale, BuildingLook.VIKING_NAMES[kind], w])
		UnitLook.own_ruler = Rulers.JARL
		var tile := BuildPanel.tile_rects(BuildPanel.grid_left(Hud.CORNER_INSET, BuildingTypes.Category.MILITARY), 320.0 - Hud.CORNER_INSET, 8)[0]
		for kind: int in BuildingLook.VIKING_NAMES:
			var tw := PixelFont.text_width(BuildPanel.tile_label(kind, 1))
			assert_true(tw + BuildPanel.LOCK_W <= tile.size.x, "%s: %s na kafelku z kłódką (%d px)" % [locale, BuildPanel.tile_label(kind, 1), tw])
		UnitLook.own_ruler = ""
	Lang.locale = "pl"
	return true
