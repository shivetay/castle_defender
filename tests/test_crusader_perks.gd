extends TestCase
## Perki krzyżowców (#1430, ADR 0252): de Molay „Montgisard” (konnica ataku w siodle +10% obrażeń, własna klasa strzelecka
## -10%), von Jungingen „Montfort” (własna linia murów i brama +10% wytrzymałości, własna lekka piechota -10% obrażeń).
## Ta sama bitwa z tym samym władcą daje zawsze ten sam przebieg.
@warning_ignore_start("integer_division")

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const SIDE := Battle.Side
const VIKINGS := preload("res://tests/test_viking_perks.gd")
const REPLAY := preload("res://tests/test_replay.gd")


## Bitwa z `test_viking_perks.gd` z władcą `attacker` w ataku i `defender` w obronie.
func _battle(attacker: String, defender: String, attackers: Array, defenders: Array, seed_value: int = 1) -> Battle:
	var fixture := VIKINGS.new()
	var b: Battle = fixture._battle(defender, attackers, defenders, seed_value)
	b.set_ruler(SIDE.ATTACKER, attacker)
	return b


func _first(b: Battle, side: int) -> Battle.Fighter:
	for f in b.fighters:
		if f.side == side:
			return f
	return null


## Bitwa jeden na jednego, w której `ruler` rządzi stroną `side` z jednostką `unit`.
func _duel(ruler: String, unit: int, side: int) -> Battle:
	var attacks := side == SIDE.ATTACKER
	return _battle(ruler if attacks else "", "" if attacks else ruler,
			[[unit if attacks else U.AXE_WARRIOR, 1]], [[U.AXE_WARRIOR if attacks else unit, 1]])


## Obrażenia uderzenia `unit` bez rozrzutu.
func _hit(ruler: String, unit: int, side: int) -> int:
	var b := _duel(ruler, unit, side)
	return b.unit_damage(_first(b, side), _first(b, SIDE.DEFENDER if side == SIDE.ATTACKER else SIDE.ATTACKER))


## Średnie trafienie `unit` z rozrzutem i premią trafienia, z wielu rzutów tym samym seedem.
func _strikes(ruler: String, unit: int, side: int, dismounted: bool = false) -> int:
	var b := _duel(ruler, unit, side)
	var f := _first(b, side)
	f.dismounted = dismounted
	var sum := 0
	for i in 200:
		sum += b._strike(f, 1000, 100)
	return sum


## Konnica ataku de Molaya bije +10% w siodle; w obronie, pieszo i w innych klasach bez premii.
func test_molay_cavalry_strikes_harder() -> bool:
	for unit: int in [U.RIDER, U.KNIGHT, U.MOUNTED_CROSSBOWMAN, U.DRAGOON]:
		assert_eq(UnitTypes.unit_class(unit), RecruitmentConfig.UnitClass.FAST, "%s to konnica" % UnitTypes.unit_name(unit))
		var plain := _strikes("", unit, SIDE.ATTACKER)
		assert_true(absi(_strikes(Rulers.MOLAY, unit, SIDE.ATTACKER) - plain * 110 / 100) <= 200, "%s w ataku +10%%" % UnitTypes.unit_name(unit))
		assert_eq(_strikes(Rulers.MOLAY, unit, SIDE.DEFENDER), _strikes("", unit, SIDE.DEFENDER), "%s w obronie" % UnitTypes.unit_name(unit))
	assert_eq(_strikes(Rulers.MOLAY, U.DRAGOON, SIDE.ATTACKER, true), _strikes("", U.DRAGOON, SIDE.ATTACKER, true), "Dragon pieszo")
	for unit: int in [U.AXE_WARRIOR, U.GAMBESON_WARRIOR, U.ARCHER, U.BALLISTA]:
		assert_eq(_strikes(Rulers.MOLAY, unit, SIDE.ATTACKER), _strikes("", unit, SIDE.ATTACKER), "%s bez premii" % UnitTypes.unit_name(unit))
		assert_eq(Rulers.strike_percent(unit, Rulers.MOLAY, false, true), 100, "%s: premia tylko dla konnicy" % UnitTypes.unit_name(unit))
	return true


## Minusy po obu stronach, w dół: strzelcy de Molaya i lekka piechota von Jungingena -10%, reszta bez zmian.
func test_weaker_classes() -> bool:
	for c: Array in [[Rulers.MOLAY, U.ARCHER, 90], [Rulers.MOLAY, U.MUSKETEER, 90], [Rulers.MOLAY, U.AXE_WARRIOR, 100],
			[Rulers.MOLAY, U.GAMBESON_WARRIOR, 100], [Rulers.MOLAY, U.RIDER, 100],
			[Rulers.JUNGINGEN, U.AXE_WARRIOR, 90], [Rulers.JUNGINGEN, U.HAJDUK, 90], [Rulers.JUNGINGEN, U.GAMBESON_WARRIOR, 100],
			[Rulers.JUNGINGEN, U.ARCHER, 100], [Rulers.JUNGINGEN, U.RIDER, 100]]:
		for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
			assert_eq(_hit(str(c[0]), int(c[1]), side), _hit("", int(c[1]), side) * int(c[2]) / 100,
					"%s: %s, strona %d" % [c[0], UnitTypes.unit_name(int(c[1])), side])
	return true


## Wał, ostrokół, Pomost i brama von Jungingena: 110%; reszta budynków i cudzy zamek bez zmian.
func test_jungingen_walls_are_stronger() -> bool:
	var fixture := VIKINGS.new()
	var army: Array = [[U.AXE_WARRIOR, 1]]
	var plain := _battle("", "", army, army)
	var home := _battle("", Rulers.JUNGINGEN, army, army)
	var away := _battle(Rulers.JUNGINGEN, "", army, army)
	for kind: int in [K.RAMPART, K.PALISADE, K.PLATFORM, K.GATE]:
		assert_eq(fixture._hp_of(home, kind), fixture._hp_of(plain, kind) * 110 / 100, "%s +10%%" % BuildingTypes.NAMES[kind])
		assert_eq(fixture._hp_of(away, kind), fixture._hp_of(plain, kind), "%s wroga bez zmian" % BuildingTypes.NAMES[kind])
	for kind: int in [K.TOWER, K.MOUND, K.MANOR]:
		assert_eq(fixture._hp_of(home, kind), fixture._hp_of(plain, kind), "%s bez zmian" % BuildingTypes.NAMES[kind])
	return true


## Oblężenie (Battle.for_castle_squads): mury gracza z von Jungingenem mają 110%, reszta zamku bez zmian.
func test_jungingen_walls_in_siege() -> bool:
	var fixture := VIKINGS.new()
	var army: Array = [[U.AXE_WARRIOR, 1]]
	var battles: Array[Battle] = []
	for id: String in ["", Rulers.JUNGINGEN]:
		var grid := BotRoster.generate(BotRoster.first_of_age(0) + 12).grid
		grid.ruler = id
		battles.append(Battle.for_castle_squads(grid, army, army, BotCastle.edge_road(grid.terrain), 1))
	var walls := 0
	for kind: int in [K.RAMPART, K.PALISADE, K.PLATFORM, K.GATE, K.TOWER, K.MANOR]:
		var plain: int = fixture._hp_of(battles[0], kind)
		if plain < 0:
			continue  # ten zamek nie ma takiego budynku
		var stronger := BuildingTypes.is_wall_line(kind) or kind == K.GATE
		walls += int(stronger)
		assert_eq(fixture._hp_of(battles[1], kind), plain * (110 if stronger else 100) / 100, "%s w Oblężeniu" % BuildingTypes.NAMES[kind])
	assert_true(walls >= 2, "zamek ma mury i bramę")
	return true


## Ten sam seed i władca: ten sam przebieg, a bez perka inny.
func test_battle_deterministic_with_each_perk() -> bool:
	var army: Array = [[U.AXE_WARRIOR, 4], [U.GAMBESON_WARRIOR, 4], [U.RIDER, 4], [U.REFLEX_ARCHER, 4]]
	var plain: Variant = REPLAY._trace(_battle("", "", army, army, 9))
	for id in Rulers.CRUSADERS:
		for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
			var traces: Array = []
			for i in 2:
				var b := _battle(id if side == SIDE.ATTACKER else "", id if side == SIDE.DEFENDER else "", army, army, 9)
				assert_eq(b.ruler_of(side), id, "bitwa zna władcę %s" % id)
				traces.append(REPLAY._trace(b))
			assert_eq(traces[0], traces[1], "%s, strona %d: ten sam przebieg" % [id, side])
			assert_true(plain != traces[0], "%s, strona %d: perk zmienia bitwę" % [id, side])
	return true


## Perki krzyżowców nie dotykają innych władców.
func test_other_rulers_unchanged() -> bool:
	for id in Rulers.SEASONAL + Rulers.CASTLE_RULERS + (["", Rulers.DEFAULT] as Array[String]):
		if Rulers.is_crusader(id):
			continue
		assert_eq(Rulers.wall_hp(1000, K.GATE, id), 900 if id == Rulers.JARL else 1000, "%s: brama" % id)
		assert_eq(Rulers.strike_percent(U.RIDER, id, false, true), 100, "%s: konnica" % id)
		assert_eq(Rulers.dealt_damage(100, U.ARCHER, id, false, false), 90 if id == Rulers.KONUNG else 100, "%s: strzelcy" % id)
		assert_eq(Rulers.dealt_damage(100, U.AXE_WARRIOR, id, false, false), 90 if id == Rulers.IEYASU else 100, "%s: lekka w ataku" % id)
	return true


## Opis ma plus i minus i mieści się po polsku i angielsku.
func test_texts() -> bool:
	Lang.load_translations()
	var was := Lang.locale
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		for id in Rulers.CRUSADERS:
			assert_eq(Rulers.innate_perk(id).split(", ").size(), 2, "%s: plus i minus" % id)
			assert_true(PixelFont.text_width(Rulers.perk_text(id)) <= RulerPanel.TEXT_W, "%s %s: perk mieści się" % [locale, id])
			assert_true(locale == "pl" or Rulers.innate_perk(id) != str(Rulers.INNATE[id]), "%s po angielsku" % id)
	Lang.locale = was
	return true
