extends TestCase
## Śnieg na budynkach (#729, ADR 0142): jedna nakładka dla wszystkich budynków i epok. Dachy pod śniegiem (najciemniejszy
## ton zostaje jako rysunek), śnieg na górnych krawędziach sylwetki, podwórza z ubitego śniegu. Sylwetka, drzwi
## i proporce bez zmian, kolory tylko z palety, deterministycznie; w cache tekstur zima to osobny zestaw.

const K := BuildingTypes.Kind


func _house() -> Image:
	return BuildingArt.make_image(K.LUMBER_HUT, 3, BuildingTypes.State.INTACT, 0, false, 0, BuildingArt.footprint(K.LUMBER_HUT))


func test_roofs_turn_to_snow_and_keep_outline() -> bool:
	var src := Image.create(8, 6, false, Image.FORMAT_RGBA8)
	for x in 8:
		src.set_pixel(x, 0, Palette.ROOF_THATCH[0])
		src.set_pixel(x, 1, Palette.ROOF_THATCH[1])
		src.set_pixel(x, 2, Palette.ROOF_SHINGLE[2])
		src.set_pixel(x, 3, Palette.ROOF_SLATE[3])
		src.set_pixel(x, 4, Palette.MASONRY[1])
	var img := src.duplicate() as Image
	SnowCover.apply(img)
	assert_eq(img.get_pixel(3, 1), Palette.SNOW_GROUND[5], "jasny ton strzechy: śnieg")
	assert_eq(img.get_pixel(3, 2), Palette.SNOW_GROUND[6], "gont: śnieg")
	assert_eq(img.get_pixel(3, 3), Palette.SNOW[3], "najjaśniejszy łupek: biel")
	assert_eq(img.get_pixel(3, 4), Palette.MASONRY[1], "kamień pod dachem bez zmian")
	assert_eq(img.get_pixel(3, 5).a, 0.0, "przezroczyste zostaje")
	# górna krawędź sylwetki (nad nią nic) dostaje śnieg, nawet z najciemniejszego tonu dachu
	assert_eq(img.get_pixel(3, 0), Palette.SNOW_GROUND[6], "krawędź pod niebem w śniegu")
	return true


func test_doors_flags_and_glow_keep_their_colors() -> bool:
	var img := Image.create(6, 4, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, Palette.TIMBER[0])
	img.set_pixel(1, 0, Palette.BUILDING_FLAGS[0])
	img.set_pixel(2, 0, Palette.WINDOW_GLOW[2])
	img.set_pixel(3, 0, Palette.BUILDING_OUTLINE)
	SnowCover.apply(img)
	assert_eq(img.get_pixel(0, 0), Palette.TIMBER[0], "drzwi bez śniegu")
	assert_eq(img.get_pixel(1, 0), Palette.BUILDING_FLAGS[0], "proporzec bez śniegu")
	assert_eq(img.get_pixel(2, 0), Palette.WINDOW_GLOW[2], "światło okna bez śniegu")
	assert_eq(img.get_pixel(3, 0), Palette.BUILDING_OUTLINE, "obrys bez śniegu")
	return true


func test_real_building_snowy_same_silhouette() -> bool:
	var plain := _house()
	var snowy := plain.duplicate() as Image
	SnowCover.apply(snowy)
	var again := plain.duplicate() as Image
	SnowCover.apply(again)
	assert_eq(snowy.get_data(), again.get_data(), "deterministycznie")
	assert_true(snowy.get_data() != plain.get_data(), "śnieg widać")
	assert_eq(snowy.get_used_rect(), plain.get_used_rect(), "ta sama sylwetka")
	var snow := 0
	for y in snowy.get_height():
		for x in snowy.get_width():
			assert_eq(snowy.get_pixel(x, y).a, plain.get_pixel(x, y).a, "przezroczystość bez zmian")
			if Palette.SNOW_GROUND.has(snowy.get_pixel(x, y)) or snowy.get_pixel(x, y) == Palette.SNOW[3]:
				snow += 1
	assert_true(snow > 10, "dach pod śniegiem")
	return true


func test_yard_becomes_trodden_snow() -> bool:
	var img := Image.create(3, 1, false, Image.FORMAT_RGBA8)
	for i in 3:
		img.set_pixel(i, 0, Palette.YARD[i])
	SnowCover.apply_yard(img)
	for i in 3:
		assert_eq(img.get_pixel(i, 0), Palette.TRODDEN_SNOW[i + 1], "podwórze %d: ubity śnieg" % i)
	return true


## Zimowe tekstury: osobny cache, drzwi i proporce jak latem (wykryte przed śniegiem), wszystkie piksele z palet.
func test_winter_textures() -> bool:
	var summer := BuildingTextures.new()
	var winter := BuildingTextures.new()
	winter.winter = true
	for kind: int in [K.LUMBER_HUT, K.MANOR, K.KEEP, K.GATE, K.TOWER]:
		for level: int in [1, 5, 11, 16]:
			var a := summer.draw_building(kind, level).get_image()
			var b := winter.draw_building(kind, level).get_image()
			assert_eq(b.get_used_rect(), a.get_used_rect(), "%d/%d: sylwetka" % [kind, level])
			assert_eq(winter.door(kind, level), summer.door(kind, level), "%d/%d: drzwi" % [kind, level])
			assert_eq(winter.flags(kind, level), summer.flags(kind, level), "%d/%d: proporce" % [kind, level])
	var tex := winter.draw_building(K.LUMBER_HUT, 3)
	winter.winter = true
	assert_true(winter.draw_building(K.LUMBER_HUT, 3) == tex, "ten sam motyw: cache zostaje")
	winter.winter = false
	assert_eq(winter.cached_count(), 0, "zmiana motywu czyści cache")
	return true
