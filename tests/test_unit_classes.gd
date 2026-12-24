extends TestCase
## Klasy jednostek (#87): 13 jednostek MVP z klasą, budynkiem i technologią według notatek
## Jednostki oraz Klasy jednostek i produkcja; przewagi klas zmieniają wynik deterministycznie;
## ikony klas 5×5 z palety.

const U := UnitTypes.Unit
const C := RecruitmentConfig.UnitClass


func test_mvp_units_and_their_classes() -> bool:
	assert_eq(UnitTypes.count(), 65,
			"13 jednostek MVP (Plan MVP), Kmieć epoki I, Zwiadowca (#92), Wóz (#235), Pawężnik i Halabardnik (#466), Kusznik (#467), Puklerznik (#468), Cieśla, Drabiniarz i Kot (#105), artyleria, Wieża oblężnicza i Górnik (#105), Pikinier i Hakownik (#622), Drab (#623), Ogniomistrz (#625), działa epoki IV (#626), Wóz wojenny (#627), Rycerz (#469), Harcownik (#817), Hajduk (#961), Gwardzista (#962), Muszkieter (#963), Strzelec wyborowy (#964), Cyrulik (#470), Fizylier, Woltyżer i Grenadier (#1087), artyleria epoki VI (#1089), Namiot medyka (#642), Strzelec konny (#624), Husarz (#1254), Rajtar (#965), Dragon (#1255), Moździerz i Kartauna (#1260), Saper (#1261), Petardier (#1262), Ułan i Kirasjer (#1088), Dobosz (#1091), Minier i Pontonier (#1090)")
	var expected := {
		U.AXE_WARRIOR: C.LIGHT, U.JAVELINEER: C.LIGHT, U.SPEARMAN: C.LIGHT,
		U.SHIELDBEARER: C.HEAVY, U.GAMBESON_WARRIOR: C.HEAVY,
		U.ARCHER: C.RANGED, U.REFLEX_ARCHER: C.RANGED,
		U.RIDER: C.FAST, U.LANCER: C.FAST,
		U.FIRE_RAISER: C.SPECIAL, U.TRACKER: C.SPECIAL, U.SCOUT: C.SPECIAL, U.WAGON: C.SPECIAL,
		U.RAM: UnitTypes.ENGINEERING, U.DIGGER: UnitTypes.ENGINEERING,
		U.PEASANT: C.LIGHT,
		U.PAVISIER: C.HEAVY, U.HALBERDIER: C.HEAVY, U.CROSSBOWMAN: C.RANGED, U.BUCKLER_SWORDSMAN: C.LIGHT,
		U.CARPENTER: UnitTypes.ENGINEERING, U.LADDERMAN: UnitTypes.ENGINEERING, U.MANTLET: UnitTypes.ENGINEERING,
		U.BALLISTA: UnitTypes.ENGINEERING, U.PERRIER: UnitTypes.ENGINEERING, U.MANGONEL: UnitTypes.ENGINEERING,
		U.TREBUCHET: UnitTypes.ENGINEERING, U.SIEGE_TOWER: UnitTypes.ENGINEERING, U.MINER: UnitTypes.ENGINEERING,
		U.PIKEMAN: C.HEAVY, U.ARQUEBUSIER: C.RANGED, U.MERCENARY: C.LIGHT, U.FIRE_MASTER: C.SPECIAL,
		U.FIELD_GUN: UnitTypes.ENGINEERING, U.CULVERIN: UnitTypes.ENGINEERING, U.BOMBARD: UnitTypes.ENGINEERING,
		U.WAR_WAGON: UnitTypes.ENGINEERING, U.KNIGHT: C.FAST, U.HARCOWNIK: C.FAST,
		U.MOUNTED_CROSSBOWMAN: C.FAST, U.HUSSAR: C.FAST, U.REITER: C.FAST, U.DRAGOON: C.FAST,
		U.UHLAN: C.FAST, U.CUIRASSIER: C.FAST, U.DRUMMER: C.SPECIAL,
	}
	for unit: int in expected:
		assert_eq(UnitTypes.unit_class(unit), expected[unit], "%s: klasa z notatki" % UnitTypes.unit_name(unit))
	# epoka I ma jednostkę w każdej z 5 klas
	var age_one := {}
	for unit in UnitTypes.count():
		if UnitTypes.age(unit) == 0 and UnitTypes.unit_class(unit) != UnitTypes.ENGINEERING:
			age_one[UnitTypes.unit_class(unit)] = true
	assert_eq(age_one.size(), RecruitmentConfig.CLASS_NAMES.size(), "epoka I: wszystkie 5 klas")
	return true


func test_units_train_in_their_class_building() -> bool:
	for unit in UnitTypes.count():
		var unit_class := UnitTypes.unit_class(unit)
		var expected := RecruitmentConfig.building_for(unit_class)
		if expected >= 0 and not UnitTypes.is_legacy(unit):
			assert_eq(UnitTypes.building(unit), expected, "%s: budynek swojej klasy" % UnitTypes.unit_name(unit))
	assert_eq(UnitTypes.building(U.HARCOWNIK), BuildingTypes.Kind.KEEP, "Harcownik: jednostka dziedzictwa z Donżonu (#817)")
	assert_eq(UnitTypes.building(U.FIRE_RAISER), BuildingTypes.Kind.TAR_KILN, "Żagwiarz w Smolarni")
	assert_eq(UnitTypes.building(U.TRACKER), BuildingTypes.Kind.SCOUT_HOUSE, "Tropiciel: Stanica zwiadu (#28)")
	return true


func test_technologies_match_the_tree() -> bool:
	for unit in UnitTypes.count():
		var tech := UnitTypes.required_tech(unit)
		if tech.is_empty():
			continue
		assert_true(TechTree.has(tech), "%s: technologia %s w drzewku" % [UnitTypes.unit_name(unit), tech])
		assert_true(TechTree.age(tech) <= UnitTypes.age(unit), "%s: technologia nie z późniejszej epoki" % UnitTypes.unit_name(unit))
		if tech != "S1":
			var effect := TechTree.effect(tech)
			# „jednostka X” albo „jednostki X i Y” (A9: Mangonela i Trebusz, #105; A14 w środku opisu, #1260)
			var units := Array(effect.split(",")).filter(func(part: String) -> bool: return part.contains("jednostki "))
			assert_true(effect.contains("jednostka " + UnitTypes.unit_name(unit))
					or units.any(func(part: String) -> bool: return part.contains(UnitTypes.unit_name(unit))),
					"%s: %s odblokowuje tę jednostkę" % [UnitTypes.unit_name(unit), tech])
	return true


func test_costs_use_goods_without_metal() -> bool:
	for unit in UnitTypes.count():
		for res: int in UnitTypes.resource_cost(unit):
			# jedyny wyjątek to Namiot medyka (#642): 25 złota, decyzja właścicielki (ADR 0194)
			assert_true(res in [EconomyConfig.Res.WOOD, EconomyConfig.Res.STONE, EconomyConfig.Res.FOOD]
					or (unit == U.MEDIC_TENT and res == EconomyConfig.Res.GOLD),
					"%s: bez metalu i złota" % UnitTypes.unit_name(unit))
		for good: int in UnitTypes.goods_cost(unit):
			assert_true(good >= 0 and good < GoodsConfig.count(), "%s: znany towar" % UnitTypes.unit_name(unit))
	var G := GoodsConfig.Good
	assert_eq(UnitTypes.goods_cost(U.ARCHER), {G.BOW: 1, G.ARROW: 30}, "Łucznik: łuk i 30 strzał (#862)")
	assert_eq(UnitTypes.goods_cost(U.SHIELDBEARER), {G.SHIELD: 1, G.LEATHER_ARMOR: 1}, "Tarczownik: tarcza i zbroja")
	assert_eq(UnitTypes.goods_cost(U.RIDER), {G.HORSE: 1, G.SADDLE: 1}, "Jeździec: koń i siodło")
	return true


func test_class_advantages() -> bool:
	assert_eq(UnitTypes.damage(U.RIDER, U.ARCHER), UnitTypes.attack(U.RIDER) * 150 / 100, "szybka ×1,5 przeciw strzeleckiej")
	assert_eq(UnitTypes.damage(U.SPEARMAN, U.RIDER), UnitTypes.attack(U.SPEARMAN) * 2, "drzewce ×2 przeciw konnicy")
	assert_eq(UnitTypes.damage(U.SHIELDBEARER, U.RIDER), UnitTypes.attack(U.SHIELDBEARER) * 150 / 100, "ciężka silna przeciw konnicy")
	assert_true(UnitTypes.damage(U.ARCHER, U.RIDER) < UnitTypes.attack(U.ARCHER), "strzelecka słaba przeciw szybkiej")
	assert_eq(UnitTypes.damage(U.RAM, U.ARCHER), UnitTypes.attack(U.RAM), "inżynieria bez przewag klas")
	assert_eq(UnitTypes.damage(U.RIDER, U.ARCHER, false), UnitTypes.attack(U.RIDER), "bez przewag: goły atak")
	return true


## Kryterium #87: przewagi klas zmieniają wynik deterministycznie.
func test_advantages_change_the_result_deterministically() -> bool:
	var plain := UnitTypes.duel(U.SPEARMAN, U.RIDER, false)
	var with_classes := UnitTypes.duel(U.SPEARMAN, U.RIDER)
	assert_eq(plain, [1, 6] as Array[int], "bez przewag Jeździec rozbija Włócznika w 6 turach")
	assert_eq(with_classes, [-1, 5] as Array[int], "z drzewcem ×2 Włócznik zabiera Jeźdźca ze sobą")
	for i in 10:
		assert_eq(UnitTypes.duel(U.SPEARMAN, U.RIDER), with_classes, "ten sam pojedynek, ten sam wynik")
	assert_eq(UnitTypes.duel(U.RIDER, U.ARCHER)[0], 0, "konnica wygrywa ze strzelcami")
	assert_eq(UnitTypes.duel(U.TRACKER, U.DIGGER)[0], 1, "Tropiciel bez ataku przegrywa")
	return true


func test_class_icons() -> bool:
	assert_eq(PixelIcons.CLASSES.size(), RecruitmentConfig.CLASS_NAMES.size(), "ikona dla każdej klasy")
	var allowed := {}
	for col: Color in Palette.AGE_I + Palette.AGE_II + Palette.AGE_III + Palette.UI:
		allowed[col.to_rgba32()] = true
	var atlas := PixelIcons.make_atlas(PixelIcons.CLASSES)
	var seen := {}
	for i in PixelIcons.CLASSES.size():
		for row: String in PixelIcons.CLASSES[i] as Array:
			assert_eq(row.length(), PixelIcons.SIZE, "ikona klasy %d: wiersz 5 znaków" % i)
		var icon := atlas.get_region(Rect2i(i * PixelIcons.SIZE, 0, PixelIcons.SIZE, PixelIcons.SIZE))
		seen[icon.get_data()] = true
		var filled := 0
		for y in PixelIcons.SIZE:
			for x in PixelIcons.SIZE:
				if icon.get_pixel(x, y).a > 0.0:
					filled += 1
					assert_true(allowed.has(icon.get_pixel(x, y).to_rgba32()), "ikona klasy %d: kolor z palety" % i)
		assert_true(filled >= 10, "ikona klasy %d czytelna" % i)
	assert_eq(seen.size(), PixelIcons.CLASSES.size(), "każda ikona klasy inna")
	return true


## Pasek planu ataku/obrony to drewniane kafelki (WOOD[1]): brązowa tarcza ciężkiej zlewa się z nimi.
## Badge jak na Wojsku trzyma klasy czytelne; od #488 tarcza ma też jasny brzeg i stalowe umbo.
func test_class_badges_readable_on_wood_tile() -> bool:
	var atlas := PixelIcons.make_atlas(PixelIcons.CLASSES)
	var badged := {}
	var pad := PixelIcons.SIZE + 2
	var heavy := RecruitmentConfig.UnitClass.HEAVY
	var heavy_icon := atlas.get_region(Rect2i(heavy * PixelIcons.SIZE, 0, PixelIcons.SIZE, PixelIcons.SIZE))
	var heavy_bare := 0
	for y in PixelIcons.SIZE:
		for x in PixelIcons.SIZE:
			var c := heavy_icon.get_pixel(x, y)
			if c.a > 0.0 and c != Palette.WOOD[1]:
				heavy_bare += 1
	assert_true(heavy_bare >= 10, "ciężka bez tła: cieniowanie odcina tarczę od WOOD[1]")
	for i in PixelIcons.CLASSES.size():
		var icon := atlas.get_region(Rect2i(i * PixelIcons.SIZE, 0, PixelIcons.SIZE, PixelIcons.SIZE))
		var badge := Image.create(pad, pad, false, Image.FORMAT_RGBA8)
		badge.fill(Palette.WOOD[1])
		for y in pad:
			for x in pad:
				badge.set_pixel(x, y, Palette.SHADOW)
		for y in PixelIcons.SIZE:
			for x in PixelIcons.SIZE:
				var c2 := icon.get_pixel(x, y)
				if c2.a > 0.0:
					badge.set_pixel(x + 1, y + 1, c2)
		badged[badge.get_data()] = true
		var visible := 0
		for y2 in pad:
			for x2 in pad:
				if badge.get_pixel(x2, y2) != Palette.WOOD[1]:
					visible += 1
		assert_true(visible >= 10, "klasa %d widoczna na drewnie z badge" % i)
	assert_eq(badged.size(), PixelIcons.CLASSES.size(), "z badge każda klasa inna na drewnie")
	return true


## Review PR 146: inżynieria nie ma ikony klasy, więc draw_class() dla -1 nic nie rysuje
## zamiast brać zły fragment atlasu.
func test_engineering_has_no_class_icon() -> bool:
	assert_true(not PixelIcons.class_region(UnitTypes.ENGINEERING).has_area(), "inżynieria: brak fragmentu")
	assert_true(not PixelIcons.class_region(PixelIcons.CLASSES.size()).has_area(), "poza zakresem: brak fragmentu")
	assert_eq(PixelIcons.class_region(2), Rect2(10, 0, 5, 5), "strzelecka: trzecia ikona")
	return true


## Każda tabela per jednostka ma wpis dla każdej jednostki (nowa jednostka nie wysypie gry).
func test_per_unit_tables_cover_all_units() -> bool:
	assert_eq(UnitTypes.SHORT_NAMES.size(), UnitTypes.count(), "krótkie nazwy")
	assert_eq(RecruitmentConfig.TRAIN_TIME_S.size(), UnitTypes.count(), "czasy szkolenia")
	return true


## Opis jednostek (po teście na telefonie): rola, przeciw komu jednostka jest silna i kto ją kontruje.
func test_every_unit_has_role_and_counters() -> bool:
	assert_eq(UnitTypes.ROLES.size(), UnitTypes.count(), "rola dla każdej jednostki")
	assert_true(UnitTypes.strong_against(U.SPEARMAN).has(C.FAST), "Włócznik silny przeciw konnicy")
	assert_true(UnitTypes.weak_against(U.RIDER).has(C.HEAVY), "Jeździec słaby przeciw ciężkiej")
	assert_true(UnitTypes.weak_against(U.RIDER).has(C.LIGHT), "i przeciw drzewcom (lekka)")
	assert_true(UnitTypes.strong_against(U.ARCHER).has(C.LIGHT), "Łucznik silny przeciw lekkiej")
	assert_true(UnitTypes.weak_against(U.ARCHER).has(C.LIGHT), "i kontrowany przez lekką w zwarciu")
	assert_true(UnitTypes.counters_text(U.RAM).begins_with("Inżynieria"), "Taran bez przewag klas")
	assert_true(UnitTypes.counters_text(U.AXE_WARRIOR).contains("Silny:") and UnitTypes.counters_text(U.AXE_WARRIOR).contains("Słaby:"),
			"linia przewag")
	return true


## Opis mieści się w szczegółach ekranu Wojsko przy wąskiej treści.
func test_info_lines_fit() -> bool:
	for width: int in [200, 240, 296]:
		for unit in UnitTypes.count():
			var lines := RecruitPanel.info_lines(unit, width, RecruitPanel.DETAIL_LINES - 1)
			assert_true(lines.size() <= RecruitPanel.DETAIL_LINES - 1, "%s: najwyżej 3 linie" % UnitTypes.unit_name(unit))
			var has_counters := false
			for l: Array in lines:
				assert_true(PixelFont.text_width(l[0] as String) <= width, "„%s” w %d px" % [l[0], width])
				if (l[0] as String).begins_with("Silny") or (l[0] as String).begins_with("Inżynieria"):
					has_counters = true
			assert_true(has_counters, "%s przy %d px: przewagi widać" % [UnitTypes.unit_name(unit), width])
	return true
