extends TestCase
## Budynki Nobunagi i Ieyasu (#1456, ADR 0254): sam wygląd, Goten na każdym poziomie inny, proporce władcy, zwykły śnieg.

const K := BuildingTypes.Kind
const S := VikingBuildingArt.Style


func _image(ruler: String, kind: int, level: int, state: int = 0, winter: bool = false, vertical: bool = false) -> Image:
	var tex := BuildingTextures.new()
	tex.winter = winter
	return tex.styled(ruler).draw_building(kind, level, state, 0, vertical).get_image()


func test_styles() -> bool:
	assert_eq(VikingBuildingArt.style_of(Rulers.NOBUNAGA), S.NOBUNAGA, "Nobunaga")
	assert_eq(VikingBuildingArt.style_of(Rulers.IEYASU), S.IEYASU, "Ieyasu")
	for age in Ages.COUNT:
		assert_eq(JapanBuildingArt.is_own_age(S.NOBUNAGA, age), age <= 2, "Nobunaga, epoka %d" % age)
		assert_eq(JapanBuildingArt.is_own_age(S.IEYASU, age), age >= 3, "Ieyasu, epoka %d" % age)
	for style: S in JapanBuildingArt.STYLES:
		assert_true(not DesertBuildingArt.is_sandy(style), "bez kolorów pustyni")
	return true


## Ten sam zamek wygląda u każdego tak samo, a rozmiar obrazu (obrys w kratkach) się nie zmienia.
func test_deterministic_and_same_size() -> bool:
	for ruler in Rulers.JAPAN:
		for kind in BuildingTypes.count():
			for level: int in [5, 20]:
				for vertical: bool in ([false, true] if kind == K.GATE else [false]):
					var a := _image(ruler, kind, level, 0, false, vertical)
					assert_eq(a.get_data(), _image(ruler, kind, level, 0, false, vertical).get_data(), "%s %d: dwa razy to samo" % [ruler, kind])
					assert_eq(a.get_size(), _image(Rulers.DEFAULT, kind, level, 0, false, vertical).get_size(), "%s %d: rozmiar" % [ruler, kind])
	return true


## Goten ma inny rysunek na każdym poziomie epok władcy; gruz i plac budowy są zwykłe.
func test_goten_levels() -> bool:
	for n in 2:
		var seen: Dictionary[int, int] = {}
		for level in range(1 + n * 15, 16 + n * 15):
			var h := hash(_image(Rulers.JAPAN[n], K.MANOR, level).get_data())
			assert_true(not seen.has(h), "poziom %d jak %d" % [level, seen.get(h, 0)])
			seen[h] = level
	for kind: int in JapanBuildingArt.OWN_KINDS:
		assert_true(JapanBuildingArt.draws(S.NOBUNAGA, kind, 15, 0) and not JapanBuildingArt.draws(S.NOBUNAGA, kind, 16, 0), "Nobunaga %d" % kind)
		assert_true(JapanBuildingArt.draws(S.IEYASU, kind, 16, 0) and not JapanBuildingArt.draws(S.IEYASU, kind, 15, 0), "Ieyasu %d" % kind)
		assert_true(not JapanBuildingArt.draws(S.NOBUNAGA, kind, 5, BuildingTypes.State.RUBBLE), "gruz %d" % kind)
		assert_true(not JapanBuildingArt.draws(S.NOBUNAGA, kind, 0, 0), "plac %d" % kind)
	return true


## Donżon, brama i Kapliczka Nobunagi rosną z każdym poziomem epoki I.
func test_levels_differ() -> bool:
	for kind: int in [K.KEEP, K.GATE, K.CHAPEL]:
		for level in range(1, 5):
			assert_true(_image(Rulers.NOBUNAGA, kind, level).get_data() != _image(Rulers.NOBUNAGA, kind, level + 1).get_data(),
					"%d: poziomy %d i %d" % [kind, level, level + 1])
	return true


## Zimą zwykły śnieg: obraz jaśnieje, a sylwetka zostaje.
func test_snow() -> bool:
	for n in 2:
		for kind: int in JapanBuildingArt.OWN_KINDS:
			var level := 5 + n * 15
			var summer := _image(Rulers.JAPAN[n], kind, level)
			var winter := _image(Rulers.JAPAN[n], kind, level, 0, true)
			assert_true(summer.get_data() != winter.get_data(), "%d: śnieg" % kind)
			for y in summer.get_height():
				for x in summer.get_width():
					assert_eq(winter.get_pixel(x, y).a, summer.get_pixel(x, y).a, "%d: sylwetka (%d, %d)" % [kind, x, y])
	return true


## Proporzec w kolorach władcy w każdej epoce, latem i zimą; łopotanie ma te same kolory co płachta. Drzwi da się znaleźć.
func test_flags_and_doors() -> bool:
	for n in 2:
		for winter: bool in [false, true]:
			var base := BuildingTextures.new()
			base.winter = winter
			var tex := base.styled(Rulers.JAPAN[n])
			for level: int in [5, 20]:
				for kind: int in [K.MANOR, K.KEEP, K.TANNERY]:
					var found := tex.flags(kind, level)
					assert_true(not found.is_empty(), "%d: proporzec" % kind)
					var img := tex.draw_building(kind, level).get_image()
					for f: Vector4i in found:
						assert_eq(f.w, BuildingTextures.IEYASU_FLAG if n == 1 else BuildingTextures.NOBUNAGA_FLAG, "%d: kolor władcy" % kind)
						assert_eq(img.get_pixel(f.x, f.y), BuildingTextures.flag_color(f.w), "%d: górny rząd" % kind)
						assert_eq(img.get_pixel(f.x, f.y + 1), BuildingTextures.flag_low(f.w), "%d: dolny rząd" % kind)
		var own := BuildingTextures.new().styled(Rulers.JAPAN[n])
		for kind: int in JapanBuildingArt.OWN_KINDS:
			assert_true(BuildingTextures.find_door(own.draw_building(kind, 5 + n * 15).get_image()) != BuildingTextures.NO_DOOR, "%d: drzwi" % kind)
	return true


## Dwór to u obu Goten, a Kapliczka i Kaplica zostają przy nazwie.
func test_names() -> bool:
	Lang.load_translations()
	for ruler in Rulers.JAPAN:
		UnitLook.own_ruler = ruler
		for level: int in [1, 6, 16, 30]:
			assert_eq(BuildingLook.own_full_name(K.MANOR, null, level), "Goten (Dwór)", "poziom %d" % level)
			for kind: int in [K.CHAPEL, K.KEEP]:
				assert_eq(BuildingLook.own_name(kind, null, level), BuildingTypes.name_of(kind, null, level), "%d bez zmian" % kind)
		assert_true(PixelFont.text_width(BuildingLook.own_name(K.MANOR)) <= QueuePanel.TITLE_W, "nazwa w kolejce")
	UnitLook.own_ruler = ""
	return true
