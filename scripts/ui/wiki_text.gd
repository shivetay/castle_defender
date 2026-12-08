class_name WikiText
extends RefCounted
## Hasła Wiki (#803, ekran z Ustawień): wszystko liczone z danych gry, bez osobnego tekstu do pilnowania.
## Działy: jednostki, budynki, klasy i przewagi (z regułami: drzewce, bełty, dziedzictwo, Odwet), towary, generałowie. Wiki pokazuje wszystkie epoki; hasło ma epokę,
## a panel przygasza te, do których gracz jeszcze nie doszedł. Hasła jednostek są bez liczb (decyzja właścicielki):
## epoka, gdzie się szkoli, ciąg produkcyjny (towar → wytwórca → z czego), kogo bije i kto ją kontruje.

enum Section { UNITS, BUILDINGS, CLASSES, GOODS, GENERALS }
## Ikona wiersza na liście: bez ikony, jednostka (PixelIcons.draw_unit_badge) albo towar (PixelIcons.draw_good).
enum Icon { NONE, UNIT, GOOD }

const SECTION_NAMES: Array[String] = ["Jednostki", "Budynki", "Klasy", "Towary", "Generałowie"]
const ENGINEERING_NAME := "inżynieria"
## Pusta lista (font nie ma pauzy).
const NONE := "brak"
## Grupa budynków, które zamek ma od startu (bez kategorii w panelu Buduj).
const STARTING_GROUP := "budynek startowy zamku"


## Hasło: tytuł, epoka (0 = I; -1: bez epoki), ikona na liście i akapity treści (panel łamie je na szerokość).
class Entry:
	var title := ""
	var age := -1
	var icon: int = Icon.NONE
	var icon_id := -1
	var body: PackedStringArray = []

	func _init(t: String, a: int, i: int = Icon.NONE, id: int = -1) -> void:
		title = t
		age = a
		icon = i
		icon_id = id


## Hasła działu `section` w kolejności listy.
static func entries(section: int) -> Array[Entry]:
	match section:
		Section.UNITS:
			return unit_entries()
		Section.BUILDINGS:
			return building_entries()
		Section.CLASSES:
			return class_entries()
		Section.GOODS:
			return good_entries()
		Section.GENERALS:
			return general_entries()
	return []


const ROMAN: Array[String] = ["I", "II", "III", "IV"]


## Napis epoki do wiersza listy, np. „E. III”.
static func age_tag(age: int) -> String:
	return "" if age < 0 else "E. %s" % ROMAN[clampi(age, 0, Ages.COUNT - 1)]


static func _join(names: PackedStringArray) -> String:
	return NONE if names.is_empty() else ", ".join(names)


# --- Jednostki ---------------------------------------------------------------------------------

## Jednostki od epoki I do IV, w każdej epoce w kolejności UnitTypes.
static func unit_order() -> Array[int]:
	var out: Array[int] = []
	for age in Ages.COUNT:
		for unit in UnitTypes.count():
			if UnitTypes.age(unit) == age:
				out.append(unit)
	return out


static func unit_entries() -> Array[Entry]:
	var out: Array[Entry] = []
	for unit in unit_order():
		var e := Entry.new(UnitTypes.unit_name(unit), UnitTypes.age(unit), Icon.UNIT, unit)
		e.body = unit_body(unit)
		out.append(e)
	return out


## Nazwa klasy jednostki, z inżynierią dla machin (UnitTypes.ENGINEERING).
static func class_name_of(unit: int) -> String:
	var c := UnitTypes.unit_class(unit)
	return ENGINEERING_NAME if c == UnitTypes.ENGINEERING else Lang.t(RecruitmentConfig.CLASS_NAMES[c])


static func unit_body(unit: int) -> PackedStringArray:
	var out: PackedStringArray = []
	out.append("%s, klasa %s." % [Ages.age_name(UnitTypes.age(unit)), class_name_of(unit)])
	var kind := UnitTypes.building(unit)
	out.append("Szkoli się w: %s." % (BuildingTypes.name_of(kind) if kind >= 0 else NONE))
	var tech := UnitTypes.required_tech(unit)
	if not tech.is_empty():
		out.append("Wymaga badania: %s." % TechTree.tech_name(tech))
	var prev := UnitTypes.predecessor(unit)
	if prev >= 0:
		out.append("Rozwija się z: %s." % UnitTypes.unit_name(prev))
	var next := UnitTypes.successor(unit)
	if next >= 0:
		out.append("Rozwija się w: %s." % UnitTypes.unit_name(next))
	out.append_array(chain_lines(unit))
	out.append_array(counter_lines(unit))
	if UnitTypes.SCOUT_ONLY.has(unit):
		out.append("Tylko zwiad: nie idzie do ataku i nie broni zamku.")
	elif not UnitTypes.in_defense(unit):
		out.append("Tylko w ataku: nie broni zamku.")
	return out


## Ciąg produkcyjny jednostki bez liczb: surowce, a potem każdy towar z wytwórcą i tym, z czego go robi.
## Towary z kosztu w zamku epoki jednostki; jednostka, która w późniejszej epoce płaci innym towarem
## (UnitTypes.AGE_GOODS_COST), ma dopisek.
static func chain_lines(unit: int) -> PackedStringArray:
	var out: PackedStringArray = []
	var res: PackedStringArray = []
	for r: int in UnitTypes.resource_cost(unit):
		res.append(Lang.t(EconomyConfig.NAMES[r]))
	out.append("Surowce: %s." % _join(res))
	var goods := UnitTypes.goods_cost(unit, UnitTypes.age(unit))
	if goods.is_empty():
		out.append("Towary: brak.")
	for good: int in goods:
		out.append(good_chain(good, UnitTypes.age(unit)))
	if UnitTypes.AGE_GOODS_COST.has(unit):
		var row: Array = UnitTypes.AGE_GOODS_COST[unit]
		var later: PackedStringArray = []
		for good: int in row[1] as Dictionary:
			later.append(Lang.t(GoodsConfig.NAMES[good]))
		out.append("W zamku epoki %s zamiast tego: %s." % [ROMAN[int(row[0])], ", ".join(later)])
	return out


## Jedna linia ciągu w epoce `age`: „Łuk: Łukmistrz, z: Drewno, Cięciwa.”
static func good_chain(good: int, age: int) -> String:
	var inputs := good_inputs(good, age)
	var maker := GoodsConfig.producer_name(good)
	if inputs.is_empty():
		return "%s: %s." % [Lang.t(GoodsConfig.NAMES[good]), maker]
	return "%s: %s, z: %s." % [Lang.t(GoodsConfig.NAMES[good]), maker, ", ".join(inputs)]


## Wejścia (surowce i towary) przepisów, które dają towar `good` do epoki `age` (próg poziomu przepisu), bez powtórzeń;
## np. strzały w epoce I są z kości, a od epoki III także z żelaza.
static func good_inputs(good: int, age: int = Ages.COUNT - 1) -> PackedStringArray:
	var out: PackedStringArray = []
	for row: Array in GoodsConfig.RECIPES:
		if not (row[5] as Dictionary).has(good) or Ages.of_level(int(row[1])) > age:
			continue
		for r: int in row[3] as Dictionary:
			if not out.has(Lang.t(EconomyConfig.NAMES[r])):
				out.append(Lang.t(EconomyConfig.NAMES[r]))
		for g: int in row[4] as Dictionary:
			if not out.has(Lang.t(GoodsConfig.NAMES[g])):
				out.append(Lang.t(GoodsConfig.NAMES[g]))
	return out


## Kogo jednostka bije i kto ją kontruje, klasami (szczegóły w dziale Klasy), plus drzewce i bełty.
static func counter_lines(unit: int) -> PackedStringArray:
	var out: PackedStringArray = []
	if UnitTypes.unit_class(unit) == UnitTypes.ENGINEERING:
		out.append("Machina: bez przewag klas, bije budynki i umocnienia.")
		return out
	var strong: PackedStringArray = []
	for c in UnitTypes.strong_against(unit):
		strong.append(Lang.t(RecruitmentConfig.CLASS_NAMES[c]))
	if UnitTypes.ARMOR_PIERCING.has(unit) and not strong.has(Lang.t(RecruitmentConfig.CLASS_NAMES[RecruitmentConfig.UnitClass.HEAVY])):
		strong.append(Lang.t(RecruitmentConfig.CLASS_NAMES[RecruitmentConfig.UnitClass.HEAVY]))
	var weak: PackedStringArray = []
	for c in UnitTypes.weak_against(unit):
		weak.append(Lang.t(RecruitmentConfig.CLASS_NAMES[c]) + (" (drzewce)" if c == RecruitmentConfig.UnitClass.LIGHT
				and UnitTypes.unit_class(unit) == RecruitmentConfig.UnitClass.FAST else ""))
	out.append("Dobrze bije: %s." % _join(strong))
	out.append("Kontruje ją: %s." % _join(weak))
	if UnitTypes.ANTI_CAVALRY.has(unit):
		out.append("Drzewce: mocno bije konnicę.")
	if UnitTypes.ARMOR_PIERCING.has(unit):
		out.append("Bełt przebija pancerz: mocno bije ciężką piechotę.")
	return out


# --- Budynki -----------------------------------------------------------------------------------

## Budynki startowe zamku (BuildingTypes.is_unique: Dwór, donżon, Strażnica z Oblężeniem…), potem budynki
## w kolejności kategorii panelu Buduj, a w kategorii od epoki I.
static func building_order() -> Array[int]:
	var out: Array[int] = []
	for kind: int in BuildingTypes.Kind.values():
		if BuildingTypes.is_unique(kind):
			out.append(kind)
	for cat in BuildingTypes.CATEGORY_NAMES.size():
		for age in Ages.COUNT:
			for kind in BuildingTypes.in_category(cat):
				if BuildPanel.age_of(kind) == age:
					out.append(kind)
	return out


static func building_entries() -> Array[Entry]:
	var out: Array[Entry] = []
	for kind in building_order():
		var e := Entry.new(BuildingTypes.name_of(kind), BuildPanel.age_of(kind))
		e.body = building_body(kind)
		out.append(e)
	out.append(trophy_entry())
	return out


## Trofeum sezonu (#822, ADR 0109): budynek spoza panelu Buduj (zakładka Trofea), z regułami, których nie ma w danych.
static func trophy_entry() -> Entry:
	var e := Entry.new(BuildingTypes.name_of(BuildingTypes.Kind.TROPHY), -1)
	e.body.append("%s." % Lang.t(BuildPanel.DESCRIPTIONS[BuildingTypes.Kind.TROPHY]))
	e.body.append("Dostajesz je po sezonie z minimum udziału, jedno na sezon. Kolor znaku i cokołu to liga na koniec sezonu.")
	e.body.append("Stawiasz je z zakładki Trofea w panelu Buduj: bez kosztu i kolejki, najwyżej jedno trofeum danego sezonu.")
	e.body.append("Top 4 sezonu dostaje też trofeum zwycięzcy z cyfrą miejsca, a 1. miejsce ma złoty wierzchołek.")
	e.body.append("W bitwie to pusta kratka: nie jest celem, wojsko przez nie przechodzi.")
	e.body.append("Rozbiórka zwraca je do kolekcji. Nowy sezon i Zacznij od nowa zdejmują trofea z zamku, kolekcja zostaje.")
	return e


static func building_body(kind: int) -> PackedStringArray:
	var out: PackedStringArray = []
	var cat := BuildingTypes.category(kind)
	var group := STARTING_GROUP if cat < 0 else Lang.t(BuildingTypes.CATEGORY_NAMES[cat]).to_lower()
	out.append("%s, %s." % [Ages.age_name(BuildPanel.age_of(kind)), group])
	if BuildPanel.DESCRIPTIONS.has(kind):
		out.append("%s." % Lang.t(BuildPanel.DESCRIPTIONS[kind]))
	var tech: String = BuildConfig.REQUIRED_TECH.get(kind, "")
	if not tech.is_empty():
		out.append("Wymaga badania: %s." % TechTree.tech_name(tech))
	if EconomyConfig.BUILDING_PRODUCTION.has(kind):
		var prod: Array = EconomyConfig.BUILDING_PRODUCTION[kind]
		out.append("Daje: %s." % Lang.t(EconomyConfig.NAMES[int(prod[0])]))
	var producer: String = GoodsConfig.PRODUCER_KINDS.get(kind, "")
	if not producer.is_empty():
		var made: PackedStringArray = []
		var inputs: PackedStringArray = []
		for row: Array in GoodsConfig.RECIPES:
			if row[0] != producer:
				continue
			for g: int in row[5] as Dictionary:
				if not made.has(Lang.t(GoodsConfig.NAMES[g])):
					made.append(Lang.t(GoodsConfig.NAMES[g]))
			for r: int in row[3] as Dictionary:
				if not inputs.has(Lang.t(EconomyConfig.NAMES[r])):
					inputs.append(Lang.t(EconomyConfig.NAMES[r]))
			for g: int in row[4] as Dictionary:
				if not inputs.has(Lang.t(GoodsConfig.NAMES[g])):
					inputs.append(Lang.t(GoodsConfig.NAMES[g]))
		out.append("Robi: %s." % _join(made))
		out.append("Z: %s." % _join(inputs))
		var units: PackedStringArray = []
		var makers: PackedStringArray = []
		for row: Array in InfoPopup.consumer_rows(kind, Ages.COUNT - 1):
			if int(row[0]) == InfoPopup.Item.UNIT:
				units.append(UnitTypes.unit_name(int(row[1])))
			else:
				makers.append(BuildingTypes.name_of(int(row[1])))
		if not units.is_empty():
			out.append("Dla jednostek: %s." % ", ".join(units))
		if not makers.is_empty():
			out.append("Dla wytwórców: %s." % ", ".join(makers))
	var trained: PackedStringArray = []
	for unit in RecruitPanel.units_for(kind):
		trained.append(UnitTypes.unit_name(unit))
	if not trained.is_empty():
		out.append("Szkoli: %s." % ", ".join(trained))
	return out


# --- Klasy i przewagi --------------------------------------------------------------------------

static func class_entries() -> Array[Entry]:
	var out: Array[Entry] = []
	var names := RecruitmentConfig.CLASS_NAMES
	for c in names.size():
		var e := Entry.new("Klasa " + names[c], -1)
		if c != RecruitmentConfig.UnitClass.SPECIAL:
			var strong: PackedStringArray = []
			var weak: PackedStringArray = []
			for d in names.size():
				if int((UnitTypes.ADVANTAGE[c] as Array)[d]) > 100:
					strong.append(names[d])
				if int((UnitTypes.ADVANTAGE[d] as Array)[c]) > 100:
					weak.append(names[d])
			e.body.append("Dobrze bije: %s." % _join(strong))
			e.body.append("Kontruje ją: %s." % _join(weak))
		else:
			e.body.append("Bez przewag klas: każda jednostka ma swoje zadanie (zwiad, ogień, wozy).")
		e.body.append("Jednostki: %s." % _join(_units_of_class(c)))
		out.append(e)
	var eng := Entry.new("Inżynieria", -1)
	eng.body.append("Machiny i działa: bez przewag klas, biją budynki i umocnienia.")
	eng.body.append("Jednostki: %s." % _join(_units_of_class(UnitTypes.ENGINEERING)))
	out.append(eng)
	var pole := Entry.new("Drzewce", -1)
	pole.body.append("Jednostki z drzewcem mocno biją konnicę, choć same są lekką albo ciężką piechotą.")
	pole.body.append("Jednostki: %s." % _join(_names(UnitTypes.ANTI_CAVALRY)))
	out.append(pole)
	var bolt := Entry.new("Bełty", -1)
	bolt.body.append("Bełt przebija pancerz: kusznicy mocniej niż inni strzelcy biją ciężką piechotę.")
	bolt.body.append("Jednostki: %s." % _join(_names(UnitTypes.ARMOR_PIERCING)))
	out.append(bolt)
	var legacy := Entry.new("Dziedzictwo", -1)
	legacy.body.append("Jednostki dziedzictwa zdobywasz w sezonie, nie badaniem. Szkoli je Donżon.")
	legacy.body.append("W ataku najwyżej %d oddział dziedzictwa. W obronie walczy tylko pierwszy." %
			UnitTypes.MAX_LEGACY_SQUADS)
	legacy.body.append("Harcownik rzuca w biegu, odskakuje przed zwarciem i nie bije budynków.")
	var leagues := PackedStringArray(TrophyNet.LEAGUE_NAMES.slice(SeasonLadder.VETERAN_LEAGUE))
	var last := leagues[leagues.size() - 1]
	leagues.remove_at(leagues.size() - 1)
	legacy.body.append("W Sezonie 1 Harcownika dostają ligi %s i %s." % [", ".join(leagues), last])
	legacy.body.append("Po odblokowaniu karta Donżonu ma przycisk %s, który otwiera szkolenie." % Lang.t(Hud.VETERANS_LABEL))
	legacy.body.append("Na Donżonie powiewa wtedy proporzec w kolorze ligi wybranej w Skarbcu, domyślnie najlepszej.")
	legacy.body.append("Jednostki: %s." % _join(_names(UnitTypes.LEGACY)))
	out.append(legacy)
	out.append(revenge_entry())
	out.append(start_entry())
	out.append(season_entry())
	out.append(hall_entry())
	out.append(ruler_entry())
	return out


static func _units_of_class(c: int) -> PackedStringArray:
	var list: Array[int] = []
	for unit in unit_order():
		if UnitTypes.unit_class(unit) == c:
			list.append(unit)
	return _names(list)


static func _names(units: Array[int]) -> PackedStringArray:
	var out: PackedStringArray = []
	for unit in units:
		out.append(UnitTypes.unit_name(unit))
	return out


# --- Towary ------------------------------------------------------------------------------------

## Epoka, od której towar da się zrobić: najwcześniejszy przepis (próg poziomu i epoka budynku wytwórcy).
static func good_age(good: int) -> int:
	var best := Ages.COUNT - 1
	for row: Array in GoodsConfig.RECIPES:
		if not (row[5] as Dictionary).has(good):
			continue
		var kind := _producer_kind(row[0] as String)
		best = mini(best, maxi(Ages.of_level(int(row[1])), BuildPanel.age_of(kind)))
	return best


static func _producer_kind(producer: String) -> int:
	for kind: int in GoodsConfig.PRODUCER_KINDS:
		if GoodsConfig.PRODUCER_KINDS[kind] == producer:
			return kind
	return -1


static func good_entries() -> Array[Entry]:
	var out: Array[Entry] = []
	for good in GoodsConfig.count():
		var e := Entry.new(Lang.t(GoodsConfig.NAMES[good]), good_age(good), Icon.GOOD, good)
		e.body.append("Robi: %s." % _join(PackedStringArray([GoodsConfig.producer_name(good)])))
		e.body.append("Z: %s." % _join(good_inputs(good)))
		var units: PackedStringArray = []
		for unit in unit_order():
			if UnitTypes.all_goods(unit).has(good):
				units.append(UnitTypes.unit_name(unit))
		var makers: PackedStringArray = []
		for producer: String in GoodsConfig.PRODUCERS:
			for row: Array in GoodsConfig.RECIPES:
				if row[0] == producer and (row[4] as Dictionary).has(good):
					var name: String = GoodsConfig.PRODUCER_NAMES[producer]
					if not makers.has(name):
						makers.append(name)
		if not units.is_empty():
			e.body.append("Biorą jednostki: %s." % ", ".join(units))
		if not makers.is_empty():
			e.body.append("Biorą wytwórcy: %s." % ", ".join(makers))
		out.append(e)
	return out


# --- Generałowie -------------------------------------------------------------------------------

const GENERAL_UNIQUE := "Nagroda top 4 sezonu: zdobywa się go w drafcie, na stałe."
const GENERAL_SHOP := "Do kupienia w Targu."
const GENERAL_RECRUIT := "Werbunek w Dworze za złoto."


## Skąd się bierze generał `kind`: draft top 4 (#826), Targ albo Dwór.
static func _general_source(kind: int) -> String:
	if Generals.is_unique(kind):
		return GENERAL_UNIQUE
	return GENERAL_SHOP if Generals.SHOP[kind] else GENERAL_RECRUIT


static func general_entries() -> Array[Entry]:
	var out: Array[Entry] = []
	for kind in Generals.NAMES.size():
		var e := Entry.new(Lang.t(Generals.NAMES[kind]), Generals.KIND_AGE[kind])
		var specs: PackedStringArray = []
		for spec: int in Generals.SPECS[kind]:
			specs.append(Lang.t(Generals.SPEC_NAMES[spec]))
		e.body.append("%s, najlepszy w: %s." % [Ages.age_name(Generals.KIND_AGE[kind]), _join(specs)])
		e.body.append("Perk: %s." % Lang.t(Generals.MAIN_PERKS[kind]))
		e.body.append(_general_source(kind))
		out.append(e)
	var perks := Entry.new("Perki dodatkowe", -1)
	perks.body.append("Generał wybiera jeden perk dodatkowy na poziomie %d." % Generals.PERK_LEVEL)
	for p in Generals.PERK_NAMES.size():
		perks.body.append("%s (%s): %s." % [Lang.t(Generals.PERK_NAMES[p]), Ages.age_name(Generals.PERK_AGE[p]),
				Lang.t(Generals.PERK_DESC[p])])
	perks.body.append("Generał dowodzi całym atakiem albo całą obroną; jego perki działają na wszystkie oddziały.")
	out.append(perks)
	return out


## Odwet (#41, ADR 0105): reguła PvP spoza danych gry. Stoi w dziale Klasy obok innych reguł, bo szósta
## zakładka nie mieści się w 320 px.
static func revenge_entry() -> Entry:
	var revenge := Entry.new("Odwet", -1)
	revenge.body.append("Raz na dobę możesz zaatakować gracza, który napadł Twój zamek w ciągu ostatniej doby, nawet gdy ma tarczę.")
	revenge.body.append("Przycisk Odwet jest w Historii obron. Napastnik musi być w Twojej epoce, a każdy atak pomścisz raz.")
	revenge.body.append("Odwet daje drewno, kamień i żywność, ale nie złoto. Ranking zmienia się jak zwykle.")
	revenge.body.append("Odwetu nie da się pomścić. Napastnik widzi w historii, że to był Odwet.")
	return revenge


## Obóz ataku (#601, #834, ADR 0110, #400): reguła planu ataku spoza danych gry, w dziale Klasy obok Odwetu.
static func start_entry() -> Entry:
	var start := Entry.new("Obóz ataku", -1)
	start.body.append("Na planie ataku wybierasz krawędź mapy, na której armia rozbija obóz i skąd wchodzi. Bez zwiadu też.")
	start.body.append("Zwiad daje drugi obóz na stronie, którą odsłonił. Przy każdym oddziale wybierasz obóz 1 albo 2.")
	start.body.append("Rezerwy wchodzą z pierwszego obozu. Na zamku-bocie jest jeden obóz.")
	return start


## Sezony i ligi (#640, ADR 0111), ze Skarbcem (#832, ADR 0108): reguły PvP spoza danych gry, obok Odwetu. Bez liczb, bo progi, minimum ataków
## i nagrody ustawia każdy sezon (zakładka „Sezon” na Tablicy pokazuje bieżące).
static func season_entry() -> Entry:
	var season := Entry.new("Sezony i ligi", -1)
	season.body.append("Sezon trwa kilka tygodni. Liga zależy od Elo z ataku albo obrony, od %s do %s." % [
			Lang.t(SeasonLadder.NAMES_GEN[0]), Lang.t(SeasonLadder.NAMES_GEN[SeasonState.TOP_LEAGUE])])
	season.body.append("Tablica, zakładka Sezon: czas do końca, Twoja liga, próg następnej, postępy i nagrody lig.")
	season.body.append("Nagrody ligi dostajesz po minimum ataków w sezonie. Bez ataków w ostatnich dniach liga spada.")
	season.body.append("Odznakę ligi widać w panelu władcy i w Rankingu. Wygrane w tygodniu dają skrzynkę w poczcie.")
	season.body.append(("%s obok Poczty w okienku władcy trzyma nagrody sezonów. Wybierasz tam herb, odznakę, tytuł"
			+ " i proporzec, które widzą inni, i stawiasz trofea na zamku.") % Lang.t(TreasuryPanel.TITLE))
	season.body.append("Bez połączenia kolekcję widać, ale wyboru nie zmienisz.")
	season.body.append("Nowy sezon zaczyna zamek od nowa na nowym terenie, a nagrody za ligę czekają w poczcie.")
	return season


## Sala chwały (#877, ADR 0100, 0114): kto do niej trafia i kiedy, spoza danych gry, obok Sezonów.
static func hall_entry() -> Entry:
	var e := Entry.new("Sala chwały", -1)
	e.body.append("Ranking, zakładka Chwała: top 4 każdego sezonu z miejscem, nickiem i odznaką ligi, na zawsze.")
	e.body.append("Trafia tu top 4 z ligi od %s wzwyż, 48 h po końcu sezonu. Bez takiego gracza miejsce jest puste." %
			Lang.t(SeasonLadder.NAMES_GEN[SeasonState.TOP_LEAGUE - 1]))
	e.body.append("Po usunięciu konta wpis zostaje jako „%s”, bez nicku i odznaki." % Lang.t(HallOfFame.DELETED_NAME))
	e.body.append("Skrzynia „%s” nad listą pokazuje podium z nagrodami top 4 trwającego sezonu." %
			Lang.t(RankingPanel.CHEST_LABEL))
	e.body.append("Top 4 dostaje też trofeum zwycięzcy z miejscem. Stawiasz je na zamku z zakładki Trofea.")
	return e


## Władcy sezonowi (#871, ADR 0096, 0112): zasady draftu i wyboru spoza danych gry, obok Sezonów. Lista władców
## i perki liczą się z Rulers.
static func ruler_entry() -> Entry:
	var e := Entry.new("Władcy", -1)
	e.body.append("%s jest zawsze dostępny i nie ma perka. Nowych władców daje draft po sezonie." % Rulers.ruler_name(
			Rulers.DEFAULT))
	e.body.append("Top 4 sezonu z ligi od %s wzwyż przez 48 h ustawia kolejność władców w poczcie albo panelu władcy." %
			Lang.t(SeasonLadder.NAMES_GEN[SeasonState.TOP_LEAGUE - 1]))
	e.body.append("Serwer przydziela ich według miejsc, każdego władcę jednej osobie. Posiadanych się nie dostaje.")
	e.body.append("Na starcie sezonu wybierasz władcę z odblokowanych. Wybór zostaje do końca sezonu.")
	for id in Rulers.SEASONAL:
		e.body.append("%s: %s." % [Rulers.ruler_name(id), Rulers.innate_perk(id)])
	e.body.append("Perk działa w każdej bitwie: w obronie zamku liczy się jego władca, w ataku władca atakującego.")
	e.body.append("Łup Wodza maleje tylko w ataku na gracza. Czas budowy Komesa dotyczy budynków z Gospodarki.")
	return e
