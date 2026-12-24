extends TestCase
## Perki Mieszka I i Jana III (#1353, ADR 0238): Mieszko „Cedynia” (lekka i ciężka piechota w obronie +10% obrażeń,
## oddziały ataku -10 morale na start), Jan „Odsiecz” (konnica w ataku -15% obrażeń od strzał, własna ciężka piechota
## -10% obrażeń). Ta sama bitwa z tym samym władcą daje zawsze ten sam przebieg.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const SIDE := Battle.Side
const VIKINGS := preload("res://tests/test_viking_perks.gd")
const REPLAY := preload("res://tests/test_replay.gd")
const OURS: Array[String] = [Rulers.MIESZKO, Rulers.JAN]
const SQL := "res://supabase/migrations/20270621100000_polish_perks.sql"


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


## Obrażenia uderzenia `unit` strony `side` w `target`, gdy tej stronie (`own`) albo przeciwnikowi rządzi `ruler`.
func _hit(ruler: String, unit: int, target: int, side: int, own: bool) -> int:
	var attacks := side == SIDE.ATTACKER
	var rules_attack := attacks == own
	var b := _battle(ruler if rules_attack else "", "" if rules_attack else ruler,
			[[unit if attacks else target, 1]], [[target if attacks else unit, 1]])
	return b.unit_damage(_first(b, side), _first(b, SIDE.DEFENDER if attacks else SIDE.ATTACKER))


## Obie piechoty Mieszka biją w obronie o 10% mocniej (w dół); w ataku i w innych klasach bez zmian.
func test_mieszko_infantry_defends_harder() -> bool:
	for unit: int in [U.AXE_WARRIOR, U.SHIELDBEARER, U.JAVELINEER, U.GAMBESON_WARRIOR]:
		var plain := _hit("", unit, U.RIDER, SIDE.DEFENDER, true)
		assert_eq(_hit(Rulers.MIESZKO, unit, U.RIDER, SIDE.DEFENDER, true), plain * 110 / 100,
				"%s w obronie" % UnitTypes.unit_name(unit))
		assert_eq(_hit(Rulers.MIESZKO, unit, U.RIDER, SIDE.ATTACKER, true), _hit("", unit, U.RIDER, SIDE.ATTACKER, true),
				"%s w ataku bez zmian" % UnitTypes.unit_name(unit))
	for unit: int in [U.ARCHER, U.RIDER, U.BALLISTA]:
		assert_eq(_hit(Rulers.MIESZKO, unit, U.AXE_WARRIOR, SIDE.DEFENDER, true), _hit("", unit, U.AXE_WARRIOR, SIDE.DEFENDER, true),
				"%s bez zmian" % UnitTypes.unit_name(unit))
	return true


## Oddziały ataku Mieszka zaczynają z morale niższym o 10; załoga jego zamku bez zmian. Charyzma to znosi.
func test_mieszko_attack_morale() -> bool:
	var army: Array = [[U.AXE_WARRIOR, 2], [U.ARCHER, 2]]
	var plain := _battle("", "", army, army)
	var attack := _battle(Rulers.MIESZKO, "", army, army)
	var home := _battle("", Rulers.MIESZKO, army, army)
	for squad in 2:
		var a := _first(plain, SIDE.ATTACKER).squad + squad
		assert_eq(attack.squad_morale(SIDE.ATTACKER, a), plain.squad_morale(SIDE.ATTACKER, a) - 10, "atak -10")
	var d := _first(plain, SIDE.DEFENDER).squad
	assert_eq(home.squad_morale(SIDE.DEFENDER, d), plain.squad_morale(SIDE.DEFENDER, d), "załoga bez zmian")
	attack.set_ruler_perk(SIDE.ATTACKER, RulerPerks.Perk.CHARISMA)
	var first := _first(plain, SIDE.ATTACKER).squad
	assert_eq(attack.squad_morale(SIDE.ATTACKER, first), plain.squad_morale(SIDE.ATTACKER, first), "z Charyzmą jak bez perka")
	return true


## Strzał w konnicę ataku Jana: 85%; konnica w obronie, uderzenie wręcz, inne klasy i pieszy Dragon bez zmian.
func test_jan_cavalry_takes_less_from_shots() -> bool:
	for c: Array in [[U.MUSKETEER, U.RIDER, SIDE.DEFENDER, 85], [U.MUSKETEER, U.RIDER, SIDE.ATTACKER, 100],
			[U.AXE_WARRIOR, U.RIDER, SIDE.DEFENDER, 100], [U.MUSKETEER, U.AXE_WARRIOR, SIDE.DEFENDER, 100],
			[U.MUSKETEER, U.DRAGOON, SIDE.DEFENDER, 85]]:
		var plain := _hit("", int(c[0]), int(c[1]), int(c[2]), false)
		assert_eq(_hit(Rulers.JAN, int(c[0]), int(c[1]), int(c[2]), false), plain * int(c[3]) / 100, "%s w %s, strona %d" % [
				UnitTypes.unit_name(int(c[0])), UnitTypes.unit_name(int(c[1])), int(c[2])])
	var damage: Array[int] = []
	for ruler: String in ["", Rulers.JAN]:
		var b := _battle(ruler, "", [[U.DRAGOON, 1]], [[U.MUSKETEER, 1]])
		_first(b, SIDE.ATTACKER).dismounted = true
		damage.append(b.unit_damage(_first(b, SIDE.DEFENDER), _first(b, SIDE.ATTACKER)))
	assert_eq(damage[1], damage[0], "Dragon, który zsiadł, nie jest konnicą")
	return true


## Wieża strzela w konnicę Jana słabiej, a działa na wieżach nie mają zniżki (jak u Konunga).
func test_jan_towers() -> bool:
	assert_eq(Rulers.arrow_damage(100, U.RIDER, Rulers.JAN, true), 85, "konny w ataku")
	assert_eq(Rulers.arrow_damage(100, U.RIDER, Rulers.JAN, false), 100, "konny w obronie albo pieszo")
	assert_eq(Rulers.arrow_damage(100, U.GAMBESON_WARRIOR, Rulers.KONUNG, false), 85, "Konung bez zmian")
	assert_eq(Rulers.arrow_damage(100, U.RIDER, Rulers.KONUNG, true), 100, "Konung nie chroni konnicy")
	return true


## Ciężka piechota Jana bije o 10% słabiej w jednostki i budynki, po obu stronach; lekka i konnica bez zmian.
func test_jan_heavy_is_weaker() -> bool:
	for c: Array in [[U.GAMBESON_WARRIOR, 90], [U.AXE_WARRIOR, 100], [U.RIDER, 100]]:
		var unit := int(c[0])
		for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
			assert_eq(_hit(Rulers.JAN, unit, U.AXE_WARRIOR, side, true), _hit("", unit, U.AXE_WARRIOR, side, true) * int(c[1]) / 100,
					"%s, strona %d" % [UnitTypes.unit_name(unit), side])
		var hits: Array[int] = []
		for ruler: String in ["", Rulers.JAN]:
			var b := _battle(ruler, "", [[unit, 1]], [[unit, 1]])
			for id: int in b.structures:
				if b.structures[id].kind == K.GATE:
					hits.append(b.structure_hit(_first(b, SIDE.ATTACKER), b.structures[id]))
		assert_eq(hits[1], hits[0] * int(c[1]) / 100, "%s w bramę" % UnitTypes.unit_name(unit))
	return true


## Ten sam seed i władca: ten sam przebieg, a bez perka inny.
func test_battle_deterministic_with_each_perk() -> bool:
	var army: Array = [[U.AXE_WARRIOR, 4], [U.GAMBESON_WARRIOR, 4], [U.RIDER, 4], [U.REFLEX_ARCHER, 4]]
	var plain: Variant = REPLAY._trace(_battle("", "", army, army, 9))
	for id in OURS:
		for side: int in [SIDE.ATTACKER, SIDE.DEFENDER]:
			var traces: Array = []
			for i in 2:
				var b := _battle(id if side == SIDE.ATTACKER else "", id if side == SIDE.DEFENDER else "", army, army, 9)
				assert_eq(b.ruler_of(side), id, "bitwa zna władcę %s" % id)
				traces.append(REPLAY._trace(b))
			assert_eq(traces[0], traces[1], "%s, strona %d: ten sam przebieg" % [id, side])
			assert_true(plain != traces[0], "%s, strona %d: perk zmienia bitwę" % [id, side])
	return true


## Serwer przepuszcza obu do ataku, a opis ma plus i minus i mieści się po polsku i angielsku.
func test_server_and_texts() -> bool:
	var sql := FileAccess.get_file_as_string(SQL)
	for id in OURS:
		assert_eq(Rulers.innate_id(id), id, "%s ma perk" % id)
		assert_true(sql.contains("'%s'" % id), "%s w ograniczeniu ataku" % id)
		assert_eq(Rulers.innate_perk(id).split(", ").size(), 2, "%s: plus i minus" % id)
	Lang.load_translations()
	var was := Lang.locale
	for locale: String in ["pl", "en"]:
		Lang.locale = locale
		for id in OURS:
			assert_true(locale == "pl" or Rulers.innate_perk(id) != str(Rulers.INNATE[id]), "%s po angielsku" % id)
			assert_true(WikiText.polish_entry(OURS).body.has("%s: %s." % [Rulers.ruler_name(id), Rulers.perk_text(id)]), "perk w Wiki")
			assert_true(PixelFont.text_width(Rulers.perk_text(id)) <= mini(RulerPanel.TEXT_W, NewSeasonPanel.text_width()),
					"%s %s: perk mieści się" % [locale, id])
	Lang.locale = was
	return true
