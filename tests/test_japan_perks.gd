extends TestCase
## Perki władców Japonii (#1454, ADR 0254): Nobunaga „Nagashino” (własna klasa strzelecka w obronie +10% obrażeń, własna
## konnica w siodle -10%), Ieyasu „Sekigahara” (załoga atakowanego zamku -10 morale na start, własna lekka piechota -10%
## obrażeń). Ta sama bitwa z tym samym władcą daje zawsze ten sam przebieg.
@warning_ignore_start("integer_division")

const U := UnitTypes.Unit
const SIDE := Battle.Side
const CRUSADER := preload("res://tests/test_crusader_perks.gd")
const REPLAY := preload("res://tests/test_replay.gd")


func _morale(b: Battle, side: int) -> Array[int]:
	var out: Array[int] = []
	for key: int in b.morale:
		if key / 10000 == side:
			out.append(b.squad_morale(side, key % 10000))
	return out


## Strzelcy obrony Nobunagi biją +10%; w ataku i w innych klasach bez premii.
func test_nobunaga_shooters_in_defence() -> bool:
	var fixture := CRUSADER.new()
	for unit: int in [U.ARCHER, U.CROSSBOWMAN, U.ARQUEBUSIER, U.MUSKETEER]:
		assert_eq(UnitTypes.unit_class(unit), RecruitmentConfig.UnitClass.RANGED, "%s to strzelcy" % UnitTypes.unit_name(unit))
		var plain: int = fixture._strikes("", unit, SIDE.DEFENDER)
		assert_true(absi(fixture._strikes(Rulers.NOBUNAGA, unit, SIDE.DEFENDER) - plain * 110 / 100) <= 200,
				"%s w obronie +10%%" % UnitTypes.unit_name(unit))
		assert_eq(fixture._strikes(Rulers.NOBUNAGA, unit, SIDE.ATTACKER), fixture._strikes("", unit, SIDE.ATTACKER),
				"%s w ataku" % UnitTypes.unit_name(unit))
	for unit: int in [U.AXE_WARRIOR, U.GAMBESON_WARRIOR, U.RIDER, U.BALLISTA]:
		assert_eq(Rulers.strike_percent(unit, Rulers.NOBUNAGA, true, true), 100, "%s bez premii" % UnitTypes.unit_name(unit))
	return true


## Minusy po obu stronach, w dół: konnica Nobunagi i lekka piechota Ieyasu -10%, reszta bez zmian.
func test_weaker_classes() -> bool:
	var fixture := CRUSADER.new()
	for c: Array in [[Rulers.NOBUNAGA, U.RIDER, 90], [Rulers.NOBUNAGA, U.LANCER, 90], [Rulers.NOBUNAGA, U.ARCHER, 100],
			[Rulers.NOBUNAGA, U.AXE_WARRIOR, 100], [Rulers.NOBUNAGA, U.GAMBESON_WARRIOR, 100],
			[Rulers.IEYASU, U.AXE_WARRIOR, 90], [Rulers.IEYASU, U.HAJDUK, 90], [Rulers.IEYASU, U.GAMBESON_WARRIOR, 100],
			[Rulers.IEYASU, U.ARCHER, 100], [Rulers.IEYASU, U.RIDER, 100]]:
		for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
			assert_eq(fixture._hit(str(c[0]), int(c[1]), side), fixture._hit("", int(c[1]), side) * int(c[2]) / 100,
					"%s: %s, strona %d" % [c[0], UnitTypes.unit_name(int(c[1])), side])
	assert_eq(Rulers.dealt_damage(100, U.DRAGOON, Rulers.NOBUNAGA, true, false), 100, "Dragon pieszo bije bez minusa")
	return true


## Ieyasu w ataku zabiera załodze 10 morale na start, u Starosty razem 20; w obronie i u atakujących nic się nie zmienia.
func test_ieyasu_garrison_morale() -> bool:
	var fixture := CRUSADER.new()
	var army: Array = [[U.AXE_WARRIOR, 4], [U.ARCHER, 4]]
	for defender: String in ["", Rulers.STAROSTA]:
		var plain: Battle = fixture._battle("", defender, army, army)
		var sieged: Battle = fixture._battle(Rulers.IEYASU, defender, army, army)
		var lower := _morale(plain, SIDE.DEFENDER)
		assert_true(not lower.is_empty(), "załoga ma oddziały")
		for i in lower.size():
			lower[i] -= 10
		assert_eq(_morale(sieged, SIDE.DEFENDER), lower, "załoga -10 (obrońca „%s”)" % defender)
		assert_eq(_morale(sieged, SIDE.ATTACKER), _morale(plain, SIDE.ATTACKER), "atakujący bez zmian")
	assert_eq(_morale(fixture._battle("", Rulers.IEYASU, army, army), SIDE.DEFENDER),
			_morale(fixture._battle("", "", army, army), SIDE.DEFENDER), "własna załoga bez zmian")
	return true


## Ten sam seed i władca: ten sam przebieg, a bez perka inny.
func test_battle_deterministic_with_each_perk() -> bool:
	var fixture := CRUSADER.new()
	var army: Array = [[U.AXE_WARRIOR, 4], [U.GAMBESON_WARRIOR, 4], [U.RIDER, 4], [U.REFLEX_ARCHER, 4]]
	var plain: Variant = REPLAY._trace(fixture._battle("", "", army, army, 9))
	for id in Rulers.JAPAN:
		for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
			var traces: Array = []
			for i in 2:
				var b: Battle = fixture._battle(id if side == SIDE.ATTACKER else "", id if side == SIDE.DEFENDER else "", army, army, 9)
				assert_eq(b.ruler_of(side), id, "bitwa zna władcę %s" % id)
				traces.append(REPLAY._trace(b))
			assert_eq(traces[0], traces[1], "%s, strona %d: ten sam przebieg" % [id, side])
			assert_true(plain != traces[0], "%s, strona %d: perk zmienia bitwę" % [id, side])
	return true


## Perki władców Japonii nie dotykają innych władców.
func test_other_rulers_unchanged() -> bool:
	for id in Rulers.SEASONAL + Rulers.CASTLE_RULERS + (["", Rulers.DEFAULT] as Array[String]):
		if Rulers.is_japan(id):
			continue
		assert_eq(Rulers.garrison_morale(id), 0, "%s: morale załogi wroga" % id)
		assert_eq(Rulers.strike_percent(U.ARCHER, id, true, false), 100, "%s: strzelcy obrony" % id)
		assert_eq(Rulers.dealt_damage(100, U.RIDER, id, false, true), 90 if id == Rulers.MANSUR else 100, "%s: konnica" % id)
		assert_eq(Rulers.dealt_damage(100, U.AXE_WARRIOR, id, false, false), 90 if id == Rulers.JUNGINGEN else 100, "%s: lekka w ataku" % id)
	return true


## Opis ma plus i minus i mieści się po polsku i angielsku.
func test_texts() -> bool:
	Lang.load_translations()
	var was := Lang.locale
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		for id in Rulers.JAPAN:
			assert_eq(Rulers.innate_perk(id).split(", ").size(), 2, "%s: plus i minus" % id)
			assert_true(PixelFont.text_width(Rulers.perk_text(id)) <= RulerPanel.TEXT_W, "%s %s: perk mieści się" % [locale, id])
			assert_true(locale == "pl" or Rulers.innate_perk(id) != str(Rulers.INNATE[id]), "%s po angielsku" % id)
	Lang.locale = was
	return true
