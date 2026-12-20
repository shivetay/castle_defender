extends TestCase
## Panel budowy (po teście na telefonie): kategorie, szczegóły z kosztem i wymaganiami, opis tego,
## co budynek daje, oraz koszt ulepszenia na karcie budynku.

const K := BuildingTypes.Kind
const VIEW := Vector2(320, 180)


func test_every_buildable_kind_is_in_exactly_one_category() -> bool:
	for kind in BuildingTypes.BUILD_BAR:
		var found := 0
		for cat in BuildingTypes.CATEGORY_NAMES.size():
			if BuildingTypes.in_category(cat).has(kind):
				found += 1
		assert_eq(found, 1, "%s w jednej kategorii" % BuildingTypes.NAMES[kind])
	assert_eq(BuildingTypes.category(K.TOWER), BuildingTypes.Category.DEFENSE, "wieża: umocnienia")
	assert_eq(BuildingTypes.category(K.BOWYER), BuildingTypes.Category.PRODUCERS, "Łukmistrz: wytwórcy")
	assert_eq(BuildingTypes.category(K.BARRACKS), BuildingTypes.Category.MILITARY, "Kwatery: wojsko")
	return true


func test_layout_fits_and_targets() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	for cat in BuildingTypes.CATEGORY_NAMES.size():
		for age in Ages.COUNT:
			var kinds := BuildPanel.shown_kinds(cat, age)
			for t in BuildPanel.tile_rects(BuildPanel.grid_left(b.x, cat), b.y, kinds.size()):
				assert_true(t.size.x >= 12 and t.size.y >= 12, "kafelek ≥ 12×12")
				assert_true(t.end.y <= BuildPanel.DETAIL_Y, "kafelki nad szczegółami")
				assert_true(t.end.x <= b.y, "w granicach treści")
			for kind in kinds:
				assert_true(PixelFont.text_width(BuildingTypes.SHORT_NAMES[kind])
						<= BuildPanel.tile_rects(BuildPanel.grid_left(b.x, cat), b.y, kinds.size())[0].size.x - 2,
						"napis „%s” mieści się" % BuildingTypes.SHORT_NAMES[kind])
	var tiles := BuildPanel.tile_rects(b.x, b.y, 1)
	for tab_label: String in BuildingTypes.CATEGORY_NAMES:
		assert_true(PixelFont.text_width(tab_label) <= BuildPanel.tab_rects(b.x, b.y)[0].size.x - 2, "zakładka „%s”" % tab_label)
	assert_true(BuildPanel.DETAIL_Y + BuildPanel.DETAIL_LINES * BuildPanel.LINE_STEP <= Hud.row_y(VIEW), "szczegóły nad przyciskami")
	var T := BuildPanel.Target
	assert_eq(BuildPanel.target_at(BuildPanel.place_rect(VIEW, b.y).get_center(), VIEW, b.x, b.y, 0), T.PLACE, "Postaw")
	assert_eq(BuildPanel.target_at(BuildPanel.close_rect(VIEW, b.y).get_center(), VIEW, b.x, b.y, 0), T.CLOSE, "Zamknij")
	assert_eq(BuildPanel.target_at(BuildPanel.tab_rects(b.x, b.y)[2].get_center(), VIEW, b.x, b.y, 0), T.TAB + 2, "zakładka")
	assert_eq(BuildPanel.target_at(tiles[0].get_center(), VIEW, b.x, b.y, 0), T.TILE, "kafelek")
	return true


## Szczegóły każdego budynku mieszczą się w szerokości (także zwężonej) i w DETAIL_LINES.
func test_details_fit_for_every_building() -> bool:
	var r := Research.new()
	var e := Economy.new(0)
	for width: int in [200, 240, 296]:
		for kind in BuildingTypes.BUILD_BAR:
			var lines := BuildPanel.detail_lines(kind, r, e, width)
			assert_true(lines.size() <= BuildPanel.DETAIL_LINES, "%s: najwyżej %d linii" % [BuildingTypes.NAMES[kind], BuildPanel.DETAIL_LINES])
			for l: Array in lines:
				var w := PixelFont.text_width(l[0] as String)
				if not (l[2] as String).is_empty():
					w += 6 + PixelFont.text_width(l[2] as String)
				assert_true(w <= width, "„%s” mieści się w %d px" % [l[0], width])
	return true


func test_details_show_cost_requirement_and_effect() -> bool:
	var r := Research.new()
	var e := Economy.new(0)
	var text := ""
	for l: Array in BuildPanel.detail_lines(K.HUNTER, r, e, 296):
		text += (l[0] as String) + "|" + (l[2] as String) + "|"
	assert_true(text.contains("Koszt:"), "koszt budowy")
	assert_true(text.contains("Wymaga: G18"), "wymagana technologia")
	assert_true(text.contains("zbadaj G18"), "stan: zablokowany")
	assert_true(BuildPanel.describe(K.HUNTER).contains("Surowe skóry"), "co robi myśliwy")
	assert_true(BuildPanel.describe(K.LUMBER_HUT).contains("Dr/h"), "chata rębacza daje drewno")
	assert_true(BuildPanel.describe(K.BARRACKS).contains("Szkoli:"), "Kwatery szkolą")
	assert_true(BuildPanel.describe(K.BOWYER).contains("poz. 3"), "łuk refleksyjny od poziomu 3")
	var tannery := BuildPanel.describe(K.TANNERY)
	assert_true(tannery.contains("Dla:") and tannery.contains(BuildingTypes.name_of(K.LEATHERWORKER)), "Garbarz: skóra dla Skórnika")
	assert_true(BuildPanel.describe(K.FLAX_FIELD).contains(BuildingTypes.name_of(K.BOWSTRING)), "Pole lnu: len dla cięciw")
	assert_true(not BuildPanel.describe(K.BOWYER).contains("Dla:"), "z jednostkami bez linii wytwórców")
	for kind in BuildingTypes.BUILD_BAR:
		assert_true(not BuildPanel.describe(kind, Ages.COUNT - 1).is_empty(),
				"opis na karcie: %s" % BuildingTypes.name_of(kind))
	e.amounts[EconomyConfig.Res.WOOD] = 0
	var poor := BuildPanel.detail_lines(K.TOWER, r, e, 296)
	var wood := "%d Dr" % BuildConfig.cost(K.TOWER, 1)[EconomyConfig.Res.WOOD]
	assert_true((poor[1][3] as PackedStringArray).has(wood), "brakujące drewno na czerwono")
	assert_eq((poor[1][3] as PackedStringArray).size(), 1, "tylko drewno, reszty starcza")
	return true


## Karta budynku pokazuje koszt i czas następnego poziomu (po teście na telefonie).
func test_card_shows_upgrade_cost() -> bool:
	var info: String = load("res://scripts/main.gd").upgrade_info(K.TOWER, 1, 3, false)
	assert_true(info.begins_with("Ulepsz: "), "koszt ulepszenia")
	assert_true(info.contains(Hud.cost_text(BuildConfig.cost(K.TOWER, 2))), "koszt poziomu 2")
	assert_true((load("res://scripts/main.gd").upgrade_info(K.TOWER, 5, 5, false) as String).begins_with("Epoka II: "),
			"poziom 5: wejście w epokę II (#34)")
	assert_true((load("res://scripts/main.gd").upgrade_info(K.TOWER, 20, 20, false) as String).begins_with("Epoka V: "),
			"poziom 5 epoki IV: wejście w epokę V (#956)")
	assert_eq(load("res://scripts/main.gd").upgrade_info(K.TOWER, 30, 30, false), "Najwyższy poziom", "poziom 5 epoki VI")
	assert_eq(load("res://scripts/main.gd").upgrade_info(K.TOWER, 1, 3, true), "Trwa budowa", "w kolejce")
	return true


## Karta z własnym stanem (raport Stanicy zwiadu, sprawdzanie Komendy umocnień) nie gubi kosztu ulepszenia
## (#1029): stan stoi nad linią „Ulepsz: …”, a na najwyższym poziomie zostaje sam.
func test_state_card_keeps_upgrade_cost() -> bool:
	var main: GDScript = load("res://scripts/main.gd")
	var upgrade: String = main.upgrade_info(K.SCOUT_HOUSE, 1, 3, false)
	assert_eq(main.state_card_info("Zwiad: Gród", K.SCOUT_HOUSE, 1, upgrade), "Zwiad: Gród\n" + upgrade,
			"raport nad kosztem")
	assert_true(Hud.card_lines(main.state_card_info("Zwiad: Gród", K.SCOUT_HOUSE, 1, upgrade), "", 1000)
			.has(upgrade), "koszt w osobnej linii karty")
	var top := BuildConfig.max_level(K.SCOUT_HOUSE, Ages.MAX_TOTAL_LEVEL)
	assert_eq(main.state_card_info("Zwiad: Gród", K.SCOUT_HOUSE, top, "Najwyższy poziom"), "Zwiad: Gród",
			"najwyższy poziom: sam raport")
	var seal: String = main.upgrade_info(K.SEAL_HOUSE, 1, 3, false)
	assert_eq(main.state_card_info("Sprawdź szczelność", K.SEAL_HOUSE, 1, seal), "Sprawdź szczelność\n" + seal,
			"Komenda umocnień: stan nad kosztem")
	return true


## Karta pokazuje wymagania następnego poziomu (po teście na telefonie), a cały opis mieści się
## w liniach karty bez ucinania „...”.
func test_card_shows_requirements_in_full() -> bool:
	var main: GDScript = load("res://scripts/main.gd")
	# Dwór stoi na ostatnim poziomie epoki (ADR 0123): w epoce budynek rośnie do 5 bez Dworu
	assert_eq(main.upgrade_needs(K.TOWER, 3, 5, false), "Wymaga: tylko surowców", "w epoce bez Dworu")
	assert_eq(main.upgrade_needs(K.TOWER, 5, 5, false), "Wymaga: Dwór w epoce II", "epoka II po przebudowie Dworu")
	assert_eq(main.upgrade_needs(K.TOWER, 10, 15, false), "Wymaga: tylko surowców", "w epoce III wieża wchodzi w epokę")
	assert_eq(main.upgrade_needs(K.MANOR, 5, 5, false),
			"Wymaga: O1 Sypanie kopców, G1 Karczowanie lasu, A7 Strzemię, G30 Kopalnia złota", "przebudowa Dworu (#34, #1036)")
	assert_true(not main.upgrade_needs_ok(K.MANOR, 5, 5, false), "bez technologii na czerwono")
	var r := Research.new()
	r.done["O1"] = true
	r.done["G1"] = true
	assert_eq(main.upgrade_needs(K.MANOR, 5, 5, false, r), "Wymaga: A7 Strzemię, G30 Kopalnia złota", "tylko brakujące")
	r.done["A7"] = true
	r.done["G30"] = true
	assert_eq(main.upgrade_needs(K.MANOR, 5, 5, false, r), "Wymaga: O1, G1, A7, G30 (zbadane)", "wszystkie zbadane")
	assert_true(main.upgrade_needs_ok(K.MANOR, 5, 5, false, r), "z technologiami na zielono")
	assert_eq(main.upgrade_needs(K.TOWER, 30, 30, false), "", "najwyższy poziom: bez linii")
	assert_eq(main.upgrade_needs(K.TOWER, 1, 3, true), "", "w budowie: bez linii")
	assert_true(main.upgrade_needs_ok(K.TOWER, 4, 5, false), "wieża 4 przy Dworze 5: zielona")
	assert_true(not main.upgrade_needs_ok(K.TOWER, 5, 5, false), "wieża 5 przy Dworze 5: czerwona")
	r.done["G6"] = true
	assert_true(not main.upgrade_needs_ok(K.MANOR, 10, 10, false, r), "Dwór epoki II bez G31: czerwona (#1038)")
	r.done["G31"] = true
	assert_true(main.upgrade_needs_ok(K.MANOR, 10, 10, false, r), "Dwór epoki II z G6 i G31: zielona")
	assert_eq(Hud.card_lines("Ulepsz: 180 Dr 60 Ka, 3:00", "", 70),
			PackedStringArray(["Ulepsz: 180 Dr", "60 Ka, 3:00"]), "koszt łamie się całymi parami")
	var view := Vector2(320, 180)
	for kind in BuildingTypes.count():
		for level in range(1, BuildingTypes.MAX_LEVEL):
			var info: String = main.upgrade_info(kind, level, 1, false)
			var needs: String = main.upgrade_needs(kind, level, 1, false)
			var lines := Hud.card_lines(info, needs, Hud.CARD_MIN_W - 8)
			var joined := " ".join(lines)
			assert_eq(joined, (info + " " + needs).strip_edges(), "%d/%d: cały tekst" % [kind, level])
			for line in lines:
				assert_true(PixelFont.text_width(line) <= Hud.CARD_MIN_W - 8, "%d/%d: „%s” mieści się" % [kind, level, line])
			for res in EconomyConfig.count():
				for line in lines:
					assert_true(not line.ends_with(" " + "%d" % BuildConfig.cost(kind, level + 1)[res]) \
							or BuildConfig.cost(kind, level + 1)[res] == 0, "%d/%d: koszt w jednej linii" % [kind, level])
			for pve: bool in [false, true]:
				var panel := Hud.card_panel(view, lines.size(), pve)
				assert_true(panel.position.y > Hud.BAR_H + 10, "%d/%d: karta pod paskiem celu" % [kind, level])
				assert_true(panel.position.x >= 0 and panel.end.x <= view.x, "%d/%d: karta na ekranie" % [kind, level])
	return true



## Review #160: Zamknij w panelu otwartym przez Zmień zostaje w trybie budowy z kosztem wybranego
## budynku w komunikacie, a otwartym przez Buduj wraca do oglądania.
func test_closing_panel_keeps_the_mode() -> bool:
	var main_script: GDScript = load("res://scripts/main.gd")
	var in_build: String = main_script.closed_message(true, K.TOWER)
	assert_true(in_build.begins_with(BuildingTypes.NAMES[K.TOWER]), "tryb budowy: komunikat o wieży")
	assert_true(in_build.contains(Hud.cost_text(BuildConfig.cost(K.TOWER, 1))), "z kosztem")
	assert_eq(main_script.closed_message(false, K.TOWER), main_script.DEFAULT_MESSAGE, "oglądanie: zwykły komunikat")
	return true



## Po teście na telefonie: brakujące surowce do budowy i ulepszenia są na czerwono.
func test_missing_resource_tokens() -> bool:
	var cost: Array[int] = [120, 40, 40, 0]
	assert_eq(Hud.missing_tokens(cost, [500, 300, 300, 50] as Array[int]).size(), 0, "na wszystko stać")
	assert_eq(Hud.missing_tokens(cost, [100, 300, 10, 50] as Array[int]), PackedStringArray(["120 Dr", "40 Ży"]), "brak drewna i żywności")
	assert_true(Hud.cost_text(cost).contains("120 Dr") and Hud.cost_text(cost).contains("40 Ży"), "fragmenty pochodzą z tekstu kosztu")
	return true


## Wytwórcy (#464): podzakładki epok I/II/III po lewej, kafelki tylko z budynkami wybranej epoki.
func test_producer_age_tabs() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var P := BuildingTypes.Category.PRODUCERS
	assert_true(BuildPanel.has_age_tabs(P), "Wytwórcy mają podzakładki epok")
	assert_true(not BuildPanel.has_age_tabs(BuildingTypes.Category.DEFENSE), "Umocnienia bez podzakładek")
	assert_eq(BuildPanel.shown_kinds(BuildingTypes.Category.DEFENSE, 2), BuildingTypes.in_category(BuildingTypes.Category.DEFENSE),
			"bez podzakładek widać całą kategorię")
	var all := 0
	for age in Ages.COUNT:
		all += BuildPanel.shown_kinds(P, age).size()
		assert_eq(BuildPanel.age_tab_label(age), ["I", "II", "III", "IV", "V", "VI"][age], "napis podzakładki")
	assert_eq(all, BuildingTypes.in_category(P).size(), "każdy wytwórca w jednej podzakładce")
	assert_true(BuildPanel.shown_kinds(P, 0).has(K.HUNTER), "Chata łowczego w epoce I")
	assert_eq(BuildPanel.shown_kinds(P, 2), [K.CHARCOAL_BURNER, K.ORE_MINE, K.FORGE, K.ARMORER,
			K.CROSSBOW_WORKSHOP, K.HERBALIST] as Array[int],
			"epoka III: łańcuch żelaza i Zielarnia")
	var ages := BuildPanel.age_tab_rects(b.x)
	assert_eq(ages.size(), BuildPanel.last_tab_age() + 1, "przycisk na epokę z budynkami")
	assert_eq(BuildPanel.last_tab_age(), 4, "epoka V z Odlewnią dział ma podzakładkę (#960)")
	var T := BuildPanel.Target
	for i in ages.size():
		assert_true(ages[i].size.x >= 12 and ages[i].size.y >= 12, "podzakładka ≥ 12×12")
		assert_true(ages[i].end.y <= BuildPanel.DETAIL_Y, "podzakładki nad szczegółami")
		assert_eq(BuildPanel.target_at(ages[i].get_center(), VIEW, b.x, b.y, P, 0), T.AGE_TAB + i, "dotyk w podzakładkę")
		assert_eq(BuildPanel.target_rect(T.AGE_TAB + i, VIEW, b.x, b.y, P), ages[i], "prostokąt podzakładki")
	assert_eq(BuildPanel.target_rect(T.AGE_TAB, VIEW, b.x, b.y, BuildingTypes.Category.DEFENSE), Rect2(),
			"bez podzakładek w Umocnieniach")
	var tile := BuildPanel.tile_rects(BuildPanel.grid_left(b.x, P), b.y, 1)[0]
	assert_true(tile.position.x >= ages[0].end.x, "kafelki na prawo od podzakładek")
	assert_eq(BuildPanel.target_at(tile.get_center(), VIEW, b.x, b.y, P, 2), T.TILE, "kafelek w epoce III")
	return true


func test_producer_age_tab_selection() -> bool:
	var panel := BuildPanel.new()
	panel.age = 2
	panel.select(K.FORGE)
	assert_eq(panel.age_tab, 2, "Kuźnia otwiera podzakładkę epoki III")
	panel._activate(BuildPanel.Target.AGE_TAB + 0)
	assert_eq(panel.age_tab, 0, "podzakładka epoki I")
	assert_eq(panel.selected, BuildPanel.shown_kinds(BuildingTypes.Category.PRODUCERS, 0)[0], "zaznacza pierwszego wytwórcę I")
	var before := panel.selected
	panel._activate(BuildPanel.Target.AGE_TAB + 1)
	assert_eq(panel.age_tab, 1, "podzakładka epoki II")
	if BuildPanel.shown_kinds(BuildingTypes.Category.PRODUCERS, 1).is_empty():
		assert_eq(panel.selected, before, "pusta epoka zostawia zaznaczenie")
	panel._activate(BuildPanel.Target.AGE_TAB + 2)
	panel._activate(BuildPanel.Target.TILE + 3)
	assert_eq(panel.selected, K.ARMORER, "Płatnerz z podzakładki III")
	panel._activate(BuildPanel.Target.TILE + 4)
	assert_eq(panel.selected, K.CROSSBOW_WORKSHOP, "Warsztat samostrzałów za Płatnerzem")
	panel._activate(BuildPanel.Target.TAB + BuildingTypes.Category.DEFENSE)
	assert_eq(panel.age_tab, 0, "zmiana kategorii wraca do epoki I")
	panel.free()
	return true


## Wytwórca mówi, do których jednostek idzie jego towar (#503), tylko z epok, które gracz już zna.
func test_producer_names_units_it_feeds() -> bool:
	assert_true(BuildPanel.describe(K.BOWYER, 0).contains("Do: Łucznik"), "Łukmistrz w epoce I: do Łucznika")
	assert_true(not BuildPanel.describe(K.BOWYER, 0).contains("Strz. refl."), "Strzelec z epoki II jeszcze ukryty")
	assert_true(BuildPanel.describe(K.BOWYER, 1).contains("Strz. refl."), "w epoce II widać Strzelca")
	assert_true(not BuildPanel.describe(K.BARRACKS, 0).contains("Do:"), "Kwatery nie są wytwórcą")
	return true


## #562 (ADR 0052): panel budowy pokazuje budynki i podzakładki epok tylko do epoki gracza; w epoce I
## nie ma Młyna, Fosy wodnej, Baszty okrągłej ani kolumny podzakładek.
func test_hides_buildings_of_higher_ages() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var C := BuildingTypes.Category
	var eco0 := BuildPanel.shown_kinds(C.ECONOMY, 0, 0)
	assert_true(not eco0.has(K.MILL), "epoka I: bez Młyna")
	assert_true(eco0.has(K.FISHER), "epoka I: Rybak jest")
	assert_true(BuildPanel.shown_kinds(C.ECONOMY, 0, 1).has(K.MILL), "epoka II: Młyn")
	var def1 := BuildPanel.shown_kinds(C.DEFENSE, 0, 1)
	assert_true(not def1.has(K.WATER_MOAT) and not def1.has(K.ROUND_TOWER), "epoka II: bez budynków epoki III")
	assert_true(BuildPanel.shown_kinds(C.DEFENSE, 0, 2).has(K.ROUND_TOWER), "epoka III: Basteja")
	for player_age in Ages.COUNT:
		for cat in BuildingTypes.CATEGORY_NAMES.size():
			for tab in player_age + 1:
				for kind in BuildPanel.shown_kinds(cat, tab, player_age):
					assert_true(BuildPanel.age_of(kind) <= player_age, "%s nie z wyższej epoki" % BuildingTypes.NAMES[kind])
	var P := C.PRODUCERS
	assert_true(not BuildPanel.has_age_tabs(P, 0), "epoka I: bez podzakładek")
	assert_eq(BuildPanel.grid_left(b.x, P, 0), b.x, "epoka I: kafelki od lewej krawędzi")
	assert_eq(BuildPanel.shown_kinds(P, 0, 0), BuildPanel.shown_kinds(P, 0), "epoka I: wytwórcy epoki I")
	assert_eq(BuildPanel.target_rect(BuildPanel.Target.AGE_TAB, VIEW, b.x, b.y, P, 0, 0), Rect2(), "bez prostokąta podzakładki")
	assert_true(BuildPanel.has_age_tabs(P, 1), "epoka II: podzakładki")
	assert_eq(BuildPanel.age_tab_rects(b.x, 1).size(), 2, "epoka II: I i II")
	assert_eq(BuildPanel.age_tab_rects(b.x, 2).size(), 3, "epoka III: I, II i III")
	var panel := BuildPanel.new()
	panel.select(K.MILL)
	assert_eq(panel.category, C.ECONOMY, "Młyn w epoce I: kategoria Gospodarka")
	assert_true(panel.selected != K.MILL, "Młyn w epoce I niewybieralny")
	panel.select(K.FORGE)
	assert_eq(panel.age_tab, 0, "Kuźnia w epoce I: bez podzakładki III")
	assert_eq(BuildPanel.age_of(panel.selected), 0, "zaznaczony wytwórca epoki I")
	panel.age = 1
	panel.select(K.MILL)
	assert_eq(panel.selected, K.MILL, "epoka II: Młyn wybieralny")
	panel.free()
	return true


## Rząd „Daje:” karty budynku (#673): surowiec na godzinę z ikoną, towary wytwórcy z ikonami, nic przed
## ukończeniem; rzędy mieszczą się w karcie, a karta z nimi zostaje pod paskiem celu.
func test_card_output_row() -> bool:
	var main: GDScript = load("res://scripts/main.gd")
	assert_eq(main.card_output(K.LUMBER_HUT, 0), [], "w budowie nic")
	var wood: Array = main.card_output(K.LUMBER_HUT, 1)
	assert_eq(wood, [[Hud.OUTPUT_RES, EconomyConfig.Res.WOOD, "+%d/h" % int(
			(EconomyConfig.BUILDING_PRODUCTION[K.LUMBER_HUT] as Array)[1][0])]], "drwal: drewno na godzinę")
	var hunter: Array = main.card_output(K.HUNTER, 1)
	assert_true(not hunter.is_empty(), "myśliwy coś robi")
	for item: Array in hunter:
		assert_eq(item[0], Hud.OUTPUT_GOOD, "towar")
		assert_eq(item[2], GoodsConfig.NAMES[int(item[1])], "nazwa towaru")
	assert_eq(main.card_output(K.RAMPART, 1), [], "wał nic nie daje")
	var width := Hud.CARD_MIN_W - 8
	var view := Vector2(320, 180)
	for kind in BuildingTypes.count():
		for level in range(1, BuildingTypes.MAX_LEVEL):
			var rows := Hud.card_output_rows(main.card_output(kind, level), width)
			var indent := PixelFont.text_width(Hud.OUTPUT_LABEL) + Hud.OUTPUT_GAP
			for row: Array in rows:
				var w := indent - Hud.OUTPUT_GAP
				for item: Array in row:
					w += Hud.OUTPUT_GAP + Hud.output_item_width(item)
				assert_true(w <= width or row.size() == 1, "%d/%d: rząd mieści się" % [kind, level])
			var lines := Hud.card_lines(main.upgrade_info(kind, level, 1, false), main.upgrade_needs(kind, level, 1, false), width)
			var panel := Hud.card_panel(view, rows.size() + lines.size())
			assert_true(panel.position.y > Hud.BAR_H + 10, "%d/%d: karta z rzędem pod paskiem celu" % [kind, level])
	return true


## Panel budowy w ramkach epoki (#673): kafelki w panelu pod zakładkami, szczegóły w drugim panelu ze wstęgą
## nad nim, Postaw i Zamknij w środku ramki, a linie opisu nad przyciskami.
func test_framed_panels_hold_their_content() -> bool:
	var b := Hud.content_bounds(VIEW, Rect2())
	var grid := BuildPanel.grid_box(b.x, b.y)
	var detail := BuildPanel.detail_box(VIEW, b.x, b.y)
	var inner_grid := grid.grow(-PixelUi.PANEL_BORDER)
	for t in BuildPanel.tab_rects(b.x, b.y):
		assert_eq(t.end.y, grid.position.y, "zakładka stoi na panelu kafelków")
	for cat in BuildingTypes.CATEGORY_NAMES.size():
		for age in Ages.COUNT:
			var kinds := BuildPanel.shown_kinds(cat, age)
			for t in BuildPanel.tile_rects(BuildPanel.grid_left(b.x, cat), b.y, kinds.size()):
				assert_true(inner_grid.encloses(t), "kafelek w ramce panelu")
			if BuildPanel.has_age_tabs(cat):
				for t in BuildPanel.age_tab_rects(b.x):
					assert_true(inner_grid.encloses(t), "podzakładka epoki w ramce panelu")
	assert_true(PixelUi.ribbon_rect(detail, "Chata łowczego (2×2)").position.y > grid.end.y, "wstęga pod panelem kafelków")
	assert_true(detail.end.y <= VIEW.y - Hud.BAR_H, "szczegóły nad dolnym paskiem")
	var inner := detail.grow(-PixelUi.PANEL_BORDER)
	var place := BuildPanel.place_rect(VIEW, b.y)
	var close := BuildPanel.close_rect(VIEW, b.y)
	assert_true(inner.encloses(place) and inner.encloses(close), "Postaw i Zamknij w ramce")
	assert_true(not place.intersects(close), "przyciski osobno")
	var body_end := detail.position.y + BuildPanel.BODY_Y + (BuildPanel.DETAIL_LINES - 2) * BuildPanel.LINE_STEP + PixelFont.LINE
	assert_true(body_end <= place.position.y, "linie opisu nad przyciskami")
	# przełącznik epoki (#664) w rzędzie Postaw i Zamknij, w ramce, obok nich
	var ages := BuildPanel.build_age_rects(VIEW, b.x, b.y, Ages.COUNT)
	assert_eq(ages.size(), Ages.COUNT, "przycisk na każdą epokę")
	assert_true(BuildPanel.build_age_rects(VIEW, b.x, b.y, 1).is_empty(), "jedna epoka: bez przełącznika")
	for r in ages:
		assert_true(inner.encloses(r), "przycisk epoki w ramce szczegółów")
		assert_eq(r.position.y, place.position.y, "w rzędzie Postaw")
		assert_true(r.end.x < place.position.x, "obok Postaw")
	assert_eq(ages[0].position.x, b.x + BuildPanel.TEXT_IN, "od lewego marginesu tekstu, bez napisu")
	return true


## Kłódka zablokowanego kafelka (#673): 7×7 ze znaków legendy i z miejscem na napis obok.
func test_lock_icon_and_tile_room() -> bool:
	assert_eq(PixelIcons.LOCK.size(), 1, "jedna kłódka")
	var rows: Array = PixelIcons.LOCK[0]
	assert_eq(rows.size(), PixelIcons.RES_SIZE, "7 wierszy")
	for row: String in rows:
		assert_eq(row.length(), PixelIcons.RES_SIZE, "7 kolumn")
		for ch in row:
			assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "znak „%s” w legendzie" % ch)
	var b := Hud.content_bounds(VIEW, Rect2())
	# kafelki kategorii z podzakładkami epok są węższe (od Odlewni dział, #960, dwie kolumny podzakładek)
	for kind in BuildingTypes.BUILD_BAR:
		var cat := BuildingTypes.category(kind)
		var w := BuildPanel.tile_rects(BuildPanel.grid_left(b.x, cat), b.y, 1)[0].size.x
		assert_true(BuildPanel.lock_fits(BuildingTypes.SHORT_NAMES[kind], w),
				"„%s” mieści się obok kłódki" % BuildingTypes.SHORT_NAMES[kind])
	return true


## 17 umocnień epoki VI (#1273) stoi w pięciu kolumnach i czterech rzędach, a do 16 budynków układ jest bez zmian.
func test_fifth_column_only_above_sixteen() -> bool:
	assert_eq(BuildPanel.tile_cols(16), 4, "16 w czterech kolumnach")
	assert_eq(BuildPanel.tile_cols(17), 5, "17 w pięciu")
	var b := Hud.content_bounds(VIEW, Rect2())
	var w := BuildPanel.tile_rects(b.x, b.y, 17)[0].size.x
	assert_true(BuildPanel.lock_fits(BuildingTypes.SHORT_NAMES[K.SLUICE], w), "Śluza z kłódką")
	assert_true(not BuildPanel.lock_fits(BuildingTypes.SHORT_NAMES[K.SEAL_HOUSE], w), "Kasztelania bez kłódki")
	return true


## Licznik zbudowanych (#672): wszystkie budynki rodzaju na mapie, także place budowy (poziom 0).
func test_built_count_counts_kind_on_map() -> bool:
	var kinds: Dictionary[int, int] = {1: K.TOWER, 2: K.LUMBER_HUT, 3: K.TOWER, 4: K.TOWER}
	assert_eq(BuildPanel.built_count(kinds, K.TOWER), 3, "trzy wieże")
	assert_eq(BuildPanel.built_count(kinds, K.LUMBER_HUT), 1, "jedna chata")
	assert_eq(BuildPanel.built_count(kinds, K.FARM), 0, "brak farmy: 0")
	return true


## Linie umocnień (wał, palisada, brama, fosy, Pomost) nie mają licznika (#672); wieże i reszta mają.
func test_built_count_hidden_for_wall_line_elements() -> bool:
	for kind: int in [K.RAMPART, K.PALISADE, K.GATE, K.DRY_MOAT, K.WATER_MOAT, K.PLATFORM]:
		assert_true(not BuildPanel.shows_count(kind), "%s bez licznika" % BuildingTypes.NAMES[kind])
	for kind: int in [K.TOWER, K.ROUND_TOWER, K.MOUND, K.LUMBER_HUT, K.BOWYER, K.BARRACKS]:
		assert_true(BuildPanel.shows_count(kind), "%s z licznikiem" % BuildingTypes.NAMES[kind])
	return true


## „Zbudowane: N” na początku opisu w szczegółach, także 0; bez licznika (−1) opis bez niego.
func test_details_show_built_count_before_description() -> bool:
	var r := Research.new()
	var e := Economy.new(0)
	var with_count := BuildPanel.detail_lines(K.LUMBER_HUT, r, e, 296, RulerPerks.Perk.NONE, 0, 0, 3)
	var last: Array = with_count[-1]
	var text := ""
	for l: Array in with_count:
		text += (l[0] as String) + " "
	assert_true(text.contains("Zbudowane: 3. "), "liczba przed opisem")
	assert_true(text.contains("Dr/h"), "opis dalej jest")
	assert_eq(last[1], Palette.THATCH[2], "w kolorze opisu")
	var zero := ""
	for l: Array in BuildPanel.detail_lines(K.LUMBER_HUT, r, e, 296, RulerPerks.Perk.NONE, 0, 0, 0):
		zero += (l[0] as String) + " "
	assert_true(zero.contains("Zbudowane: 0"), "zero też widać")
	var none := ""
	for l: Array in BuildPanel.detail_lines(K.LUMBER_HUT, r, e, 296):
		none += (l[0] as String) + " "
	assert_true(not none.contains("Zbudowane"), "bez licznika domyślnie")
	for width: int in [200, 240, 296]:
		for kind in BuildingTypes.BUILD_BAR:
			var lines := BuildPanel.detail_lines(kind, r, e, width, RulerPerks.Perk.NONE, 0, 0, 99)
			assert_true(lines.size() <= BuildPanel.DETAIL_LINES, "z licznikiem najwyżej %d linii" % BuildPanel.DETAIL_LINES)
			for l: Array in lines:
				assert_true(PixelFont.text_width(l[0] as String) <= width, "„%s” mieści się" % l[0])
	return true
