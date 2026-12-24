extends TestCase
## Mieszko I i Jan III (#1351, ADR 0238): identyfikatory jak na serwerze, stan z Edge Function `rulers`, wybór do nowego
## zamku jak u wikingów, a ostrokół, nazwy i budynki jak u Kasztelana. Perki dochodzą w #1353, wygląd w #1352.

const NOW := 1_800_000_000
const MIGRATION := "res://supabase/migrations/20270619100000_polish_rulers.sql"
const EDGE := "res://supabase/functions/rulers/index.ts"
const OURS: Array[String] = [Rulers.MIESZKO, Rulers.JAN]


func _state(extra: Dictionary = {}) -> RulerNet.State:
	var d := {"now": NOW, "vikings": ["jan", "mieszko"], "castle": null, "new_castle": true}
	d.merge(extra, true)
	return RulerNet.parse_state(d)


func test_ids_match_server() -> bool:
	assert_true(FileAccess.get_file_as_string(MIGRATION).contains("array['jarl', 'konung', 'mieszko', 'jan']"), "migracja")
	assert_true(FileAccess.get_file_as_string(EDGE).contains("\"jarl\", \"konung\", \"mieszko\", \"jan\""), "Edge Function")
	assert_eq(Rulers.CASTLE_RULERS, Rulers.VIKINGS + OURS, "kolejność z katalogu")
	for id in OURS:
		assert_true(Rulers.is_known(id) and Rulers.is_castle_ruler(id), "%s znany" % id)
		assert_true(not Rulers.is_viking(id) and not Rulers.is_seasonal(id), "%s ani wiking, ani sezonowy" % id)
	for id: String in [Rulers.DEFAULT, "krol"] + Rulers.SEASONAL:
		assert_true(not Rulers.is_castle_ruler(id), "%s nie jest na jeden zamek" % id)
	assert_eq([Rulers.ruler_name(Rulers.MIESZKO), Rulers.ruler_name(Rulers.JAN)], ["Mieszko I", "Jan III"], "imiona")
	return true


## Bez perków aż do #1353: bitwa nie zna władcy, a opis nie obiecuje premii.
func test_no_perk_yet() -> bool:
	for id in OURS:
		assert_eq(Rulers.innate_id(id), "", "%s bez perka w bitwie" % id)
		assert_eq(Rulers.perk_text(id), Lang.t(Rulers.NO_PERKS), "%s: opis" % id)
	return true


## Zakaz ostrokołu, nazwy jednostek i budynków dotyczą tylko wikingów.
func test_not_treated_as_vikings() -> bool:
	for id in OURS:
		for level: int in [1, 10, 11]:
			assert_true(not Rulers.forbids(id, BuildingTypes.Kind.PALISADE, level), "%s stawia ostrokół %d" % [id, level])
		for unit: int in UnitLook.VIKING_NAMES:
			assert_true(not UnitLook.is_restyled(unit, id), "%s bez wikińskich nazw" % id)
	assert_true(Rulers.forbids(Rulers.JARL, BuildingTypes.Kind.PALISADE, 1), "wiking dalej bez ostrokołu")
	return true


func test_state_and_choices() -> bool:
	var s := _state()
	assert_eq(s.vikings, OURS, "posiadani w stałej kolejności")
	assert_eq(s.new_castle_choices(), ["kasztelan", "mieszko", "jan"] as Array[String], "wybór do nowego zamku")
	assert_eq(s.choices(), ["kasztelan"] as Array[String], "na starcie sezonu ich nie ma")
	assert_true(s.needs_choice("mieszko") and not s.needs_choice("kasztelan"), "wybór idzie na serwer")
	s = _state({"castle": "jan", "new_castle": false, "season": 3,
			"unlocked": [{"ruler": "wodz", "season": 1, "usable": true}]})
	assert_eq([s.castle, s.locked_fix()], ["jan", "jan"], "władca zamku")
	assert_true(not s.can_choose() and s.viking_choices().is_empty(), "w trakcie zamku bez wyboru")
	return true


## Ekran nowego zamku: wybór wymaga serwera, a podpowiedź mówi o zamku, nie o sezonie.
func test_new_castle_screen() -> bool:
	var p := NewSeasonPanel.new()
	p.open_new_castle(_state())
	for id in OURS:
		p.selected = id
		assert_true(p.needs_server(), "%s tylko z serwerem" % id)
		assert_eq(SeasonRulerPanel.choose_hint(id), Lang.t(SeasonRulerPanel.CHOOSE_HINT_CASTLE), "%s: podpowiedź" % id)
	p.free()
	return true


## Sam Mieszko albo Jan nie pokazuje w Wiki hasła o wikingach.
func test_no_viking_entry_in_wiki() -> bool:
	var plain := WikiText.entries(WikiText.Section.CLASSES).size()
	assert_eq(WikiText.entries(WikiText.Section.CLASSES, OURS).size(), plain, "bez hasła Wikingowie")
	assert_eq(WikiText.entries(WikiText.Section.CLASSES, [Rulers.JAN, Rulers.JARL] as Array[String]).size(), plain + 1,
			"z Jarlem hasło jest")
	return true
