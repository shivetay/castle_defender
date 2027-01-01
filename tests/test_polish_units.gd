extends TestCase
## Nazwy i ikony jednostek Mieszka I i Jana III (#1354, ADR 0238) oraz Saladyna i Al-Mansura (#1409, ADR 0250),
## de Molaya i von Jungingena (#1431, ADR 0252): po cztery u każdego, jeden nie zmienia jednostek drugiego, wikingowie
## zostają bez zmian, a przebieg bitwy nie zależy od nazw.

const U := UnitTypes.Unit
const VIEW := Vector2(320, 180)
const REPLAY := preload("res://tests/test_replay.gd")
const VIKINGS := preload("res://tests/test_viking_perks.gd")
const EXPECTED: Dictionary[String, Dictionary] = {
	Rulers.MIESZKO: {U.AXE_WARRIOR: "Woj (Topornik)", U.RIDER: "Konny woj (Jeździec)",
			U.GAMBESON_WARRIOR: "Pancerny (Drużynnik)", U.LANCER: "Witeź (Kopijnik)"},
	Rulers.JAN: {U.MERCENARY: "Wybraniec (Drab)", U.MUSKETEER: "Janczar (Muszkieter)",
			U.GUARDSMAN: "Drabant (Gwardzista z partyzaną)", U.REITER: "Arkebuzer (Rajtar)"},
	Rulers.SALADYN: {U.RIDER: "Beduin (Jeździec)", U.GAMBESON_WARRIOR: "Mameluk (Drużynnik)",
			U.REFLEX_ARCHER: "Nabbal (Strzelec z łukiem refleksyjnym)", U.LANCER: "Faris (Kopijnik)"},
	Rulers.MANSUR: {U.ARQUEBUSIER: "Andaluz (Hakownik)", U.MOUNTED_CROSSBOWMAN: "Spahis (Strzelec konny)",
			U.MUSKETEER: "Arma (Muszkieter)", U.GUARDSMAN: "Mechazni (Gwardzista z partyzaną)"},
	Rulers.MOLAY: {U.AXE_WARRIOR: "Giermek (Topornik)", U.RIDER: "Turkopol (Jeździec)",
			U.GAMBESON_WARRIOR: "Serwient (Drużynnik)", U.LANCER: "Brat rycerz (Kopijnik)"},
	Rulers.JUNGINGEN: {U.AXE_WARRIOR: "Knecht (Topornik)", U.GAMBESON_WARRIOR: "Półbrat (Drużynnik)",
			U.KNIGHT: "Rycerz zakonny (Rycerz)", U.MERCENARY: "Zaciężny (Drab)"},
	Rulers.NOBUNAGA: {U.SPEARMAN: "Ashigaru (Włócznik)", U.GAMBESON_WARRIOR: "Samuraj (Drużynnik)",
			U.LANCER: "Konny samuraj (Kopijnik)", U.ARQUEBUSIER: "Teppo (Hakownik)"},
	Rulers.IEYASU: {U.MERCENARY: "Ashigaru (Drab)", U.PIKEMAN: "Nagae-yari (Pikinier)",
			U.GUARDSMAN: "Hatamoto (Gwardzista z partyzaną)", U.MUSKETEER: "Teppo (Muszkieter)"},
}


func _reset() -> void:
	UnitLook.own_ruler = ""
	Lang.locale = "pl"


## Obie nazwy na karcie tylko u jednostek tego władcy, reszta zwykła.
func test_names_follow_ruler() -> bool:
	for ruler: String in EXPECTED:
		UnitLook.own_ruler = ruler
		for unit in UnitTypes.count():
			var full := EXPECTED[ruler].get(unit, UnitTypes.unit_name(unit)) as String
			assert_eq(UnitLook.own_full_name(unit), full, "%s: karta" % ruler)
			assert_eq(UnitLook.own_name(unit), full.get_slice(" (", 0) if EXPECTED[ruler].has(unit) else full, "%s: nazwa" % ruler)
	UnitLook.own_ruler = Rulers.JARL
	assert_eq(UnitLook.own_name(U.AXE_WARRIOR), "Berserk", "wiking bez zmian")
	_reset()
	return true


## Każda nazwa ma ikonę 5×5 z legendy, inną niż zwykłe, wikińskie i innych władców.
func test_icons() -> bool:
	assert_eq(PixelIcons.RULER_UNITS.keys(), UnitLook.RULER_NAMES.keys(), "ci sami władcy")
	for ruler: String in PixelIcons.RULER_UNITS:
		assert_eq(PixelIcons.RULER_UNITS[ruler].keys(), UnitLook.RULER_NAMES[ruler].keys(), "%s: ikona do każdej nazwy" % ruler)
	var ours: Array = PixelIcons.MIESZKO_UNITS.values() + PixelIcons.JAN_UNITS.values() \
			+ PixelIcons.SALADYN_UNITS.values() + PixelIcons.MANSUR_UNITS.values() \
			+ PixelIcons.MOLAY_UNITS.values() + PixelIcons.JUNGINGEN_UNITS.values() \
			+ PixelIcons.NOBUNAGA_UNITS.values() + PixelIcons.IEYASU_UNITS.values()
	var seen := {}
	for rows: Array in PixelIcons.UNITS + PixelIcons.VIKING_UNITS.values() + ours:
		seen[rows] = true
	assert_eq(seen.size(), UnitTypes.count() + UnitLook.VIKING_NAMES.size() + 32, "każda ikona jest inna")
	for rows: Array in ours:
		assert_eq(rows.size(), PixelIcons.SIZE, "5 wierszy")
		for row: String in rows:
			assert_eq(row.length(), PixelIcons.SIZE, "wiersz „%s” ma 5 znaków" % row)
			for ch in row:
				assert_true(ch == "." or PixelIcons.LEGEND.has(ch), "znak „%s” w legendzie" % ch)
	return true


## Rywal widzi styl właściciela oddziału: bitwa zna władcę każdej strony.
func test_style_per_side() -> bool:
	var army: Array = [[U.RIDER, 2]]
	var b: Battle = VIKINGS.new()._battle(Rulers.JAN, army, army)
	b.set_ruler(Battle.Side.ATTACKER, Rulers.MIESZKO)
	assert_true(UnitLook.is_restyled(U.RIDER, b.ruler_of(Battle.Side.ATTACKER)), "Jeździec Mieszka")
	assert_true(not UnitLook.is_restyled(U.RIDER, b.ruler_of(Battle.Side.DEFENDER)), "Jeździec Jana zwykły")
	assert_true(UnitLook.is_restyled(U.REITER, b.ruler_of(Battle.Side.DEFENDER)), "Rajtar Jana")
	return true


## Ta sama bitwa ma tę samą sumę kontrolną z nowymi nazwami i bez nich.
func test_battle_ignores_names() -> bool:
	for ruler: String in EXPECTED:
		var army: Array = []
		for unit: int in EXPECTED[ruler]:
			army.append([unit, 3])
		var traces: Array = []
		for own: String in ["", ruler]:
			UnitLook.own_ruler = own
			var b: Battle = VIKINGS.new()._battle(ruler, army, army, 7)
			b.set_ruler(Battle.Side.ATTACKER, ruler)
			traces.append(REPLAY._trace(b))
		assert_eq(traces[0], traces[1], "%s: ten sam przebieg" % ruler)
	_reset()
	return true


func test_widths() -> bool:
	Lang.load_translations()
	var bounds := Hud.content_bounds(VIEW, Rect2())
	var width := int(bounds.y - bounds.x) - 2 * RecruitPanel.TEXT_IN
	var tile := int(RecruitPanel.tile_rects(bounds.x, bounds.y, 1)[0].size.x)
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		for ruler: String in EXPECTED:
			UnitLook.own_ruler = ruler
			for unit: int in EXPECTED[ruler]:
				var short := UnitLook.own_short(unit)
				var short_w := PixelFont.text_width(short)
				assert_true(short_w <= QueuePanel.TITLE_W, "%s: kolejka „%s”" % [locale, short])
				assert_true(short_w + RecruitPanel.TILE_NAME_IN + RecruitPanel.COUNT_IN + PixelFont.text_width("999") <= tile,
						"%s: kafelek „%s”" % [locale, short])
				assert_true(PixelFont.text_width(UnitLook.own_full_name(unit)) <= width, "%s: karta „%s”" % [locale, short])
	_reset()
	return true


## Cele samouczka: Wojowie, Giermkowie albo Knechci zamiast Toporników i dalej ostrokół, u Jana bez zmian.
func test_tutorial_goals() -> bool:
	var grid := BuildGrid.new(TerrainMap.generate(1337))
	var stems: Dictionary[String, String] = {Rulers.MIESZKO: "Woj", Rulers.MOLAY: "Gierm", Rulers.JUNGINGEN: "Knecht"}
	for ruler: String in stems:
		var changed := 0
		for g: Array in TutorialGoals.GOALS:
			grid.ruler = Rulers.JAN
			assert_eq(TutorialGoals.goal_text(g, grid), g[4] as String, "Jan: cel bez zmian")
			grid.ruler = ruler
			var text := TutorialGoals.goal_text(g, grid)
			if text != g[4]:
				changed += 1
				assert_true(text.contains("%d %s" % [int(g[3]), stems[ruler]]), "„%s”: liczba i nazwa" % text)
			var axe := int(g[1]) == TutorialGoals.Check.UNIT and int(g[2]) == U.AXE_WARRIOR
			assert_eq(text != g[4], axe, "„%s”: tylko Topornik" % text)
		assert_eq(changed, TutorialGoals.RULER_UNIT_TEXTS[ruler].size(), "%s: każdy tekst ma swój cel" % ruler)
	return true
