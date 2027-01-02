extends TestCase
## Wiki (#803): hasła z danych gry dla każdej jednostki, budynku, towaru i generała, reguły PvP (Odwet, #41; Start ataku, #834;
## Sezony i ligi, #640; Władcy, #871), hasła jednostek z liczbami tylko w oddziale i koszcie (#919),
## a lista, zakładki i treść mieszczą się na ekranie 320×180.

const U := UnitTypes.Unit
const K := BuildingTypes.Kind
const G := GoodsConfig.Good
const S := WikiText.Section
const VIEW := Vector2(320, 180)
const LEFT := float(Hud.CORNER_INSET)
const RIGHT := 320.0 - Hud.CORNER_INSET


func _find(list: Array[WikiText.Entry], title: String) -> WikiText.Entry:
	for e in list:
		if e.title == title:
			return e
	return null


func _text(e: WikiText.Entry) -> String:
	return " ".join(e.body)


## Każdy dział ma hasła, a jednostki, budynki i towary są wszystkie, każde raz.
func test_every_item_has_entry() -> bool:
	for section in WikiText.SECTION_NAMES.size():
		assert_true(not WikiText.entries(section).is_empty(), "dział %s" % WikiText.SECTION_NAMES[section])
	assert_eq(WikiText.entries(S.UNITS).size(), UnitTypes.count(), "każda jednostka")
	assert_eq(WikiText.entries(S.GOODS).size(), GoodsConfig.count(), "każdy towar")
	var kinds := 0
	for cat in BuildingTypes.CATEGORY_NAMES.size():
		kinds += BuildingTypes.in_category(cat).size()
	for kind: int in BuildingTypes.Kind.values():
		if BuildingTypes.is_unique(kind):
			kinds += 1
	assert_eq(WikiText.entries(S.BUILDINGS).size(), kinds + 1, "każdy budynek z panelu Buduj, startowy i trofeum sezonu")
	assert_eq(WikiText.entries(S.GENERALS).size(), Generals.NAMES.size() + 1, "generałowie i perki dodatkowe")
	return true


## Jeńcy (#1424, ADR 0256) w dziale Klasy: skąd się biorą, do czego służą i kiedy przepadają, bez liczb.
func test_captives_entry() -> bool:
	var e := _find(WikiText.entries(S.CLASSES), "Jeńcy")
	assert_true(e != null, "hasło Jeńcy")
	var text := "\n".join(e.body)
	for part: String in ["Wygrany atak na innego gracza", "Odwet jeńców nie dają", "W Kolejce", "Nadmiar przepada", "z końcem sezonu"]:
		assert_true(text.contains(part), "Wiki mówi: %s" % part)
	return true


## Reguły PvP spoza danych gry w dziale Klasy: Odwet (#41, ADR 0105) bez złota, raz na dobę, z Historii obron;
## Sezony i ligi (#640, ADR 0111).
func test_pvp_entries() -> bool:
	var e := _find(WikiText.entries(S.CLASSES), "Odwet")
	assert_true(e != null, "hasło Odwet")
	var text := _text(e)
	assert_true(text.contains("Raz na dobę") and text.contains("tarczę"), "raz na dobę mimo tarczy")
	assert_true(text.contains("Historii obron"), "gdzie jest przycisk")
	assert_true(text.contains("nie złoto"), "bez złota")
	assert_eq(e.age, -1, "bez epoki")
	var season := _find(WikiText.entries(S.CLASSES), "Sezony i ligi")
	assert_true(season != null, "hasło Sezony i ligi (#640)")
	text = _text(season)
	assert_true(text.contains("zakładka Sezon") and text.contains("panelu władcy"), "gdzie widać sezon i ligę")
	assert_true(text.contains("od Drewnianej do Cesarskiej"), "nazwy lig")
	assert_true(text.contains("minimum ataków") and text.contains("spada"), "minimum i aktywność")
	assert_true(text.contains(TreasuryPanel.TITLE) and text.contains("okienku władcy"), "gdzie jest Skarbiec (#832)")
	assert_true(text.contains("herb, odznakę, tytuł") and text.contains("trofea"), "co wybierasz w Skarbcu")
	assert_true(text.contains("Bez połączenia"), "Skarbiec offline")
	assert_true(text.contains("Ranking każdej epoki jest osobny") and text.contains("Po pierwszej bitwie"), "ranking z zakładkami epok (ADR 0177)")
	assert_true(text.contains("zestaw portretu") and text.contains(RulerLookPanel.TITLE) and text.contains("na zawsze"),
			"zestawy portretu: co dają, gdzie się wybiera, trwałość (#60)")
	assert_true(text.contains("ozdoba") and text.contains("w sklepie") and text.contains("od admina")
			and text.contains("liga ich nie daje"), "ozdoby: skąd są, bez ligi (#60, ADR 0158)")
	assert_true(not text.contains("zakładka Portret"), "bez zakładki Portret w Skarbcu (ADR 0158)")
	assert_true(text.contains("za złoto w Targu") and text.contains(ShopPanel.TAB_LABELS[ShopPanel.Tab.DECOR])
			and text.contains("raz, na zawsze"), "kosmetyka w sklepie: za złoto, gdzie, raz na zawsze (#1069)")
	assert_true(text.contains("za pieniądze") and text.contains("Zwrot pieniędzy") and text.contains("Flaga zamku powiewa na Dworze")
			and text.contains("zakładce Flaga"), "dekoracje za pieniądze i flaga zamku (ADR 0241)")
	assert_true(text.contains("tytuł gracza") and text.contains("Tytuły") and text.contains("lig niższych")
			and text.contains("od admina") and text.contains("osobna nagroda"), "tytuły gracza: gdzie, skąd, osobno od tytułu ligi (#1292)")
	Lang.load_translations()
	Lang.locale = "en"
	var en := _text(_find(WikiText.entries(S.CLASSES), "Seasons and leagues"))
	assert_true(en.contains("player title") and en.contains("Titles"), "tytuły gracza po angielsku")
	Lang.locale = "pl"

	assert_eq(season.age, -1, "bez epoki")
	var hall := _find(WikiText.entries(S.CLASSES), "Sala chwały")
	assert_true(hall != null, "hasło Sala chwały (#877)")
	text = _text(hall)
	assert_true(text.contains("zakładka Chwała") and text.contains(RankingPanel.CHEST_LABEL) and text.contains("podium"),
			"gdzie jest Sala i nagrody top 4")
	assert_true(text.contains("od Złotej") and text.contains("48 h") and text.contains("puste"), "próg, czas i puste miejsce")
	assert_true(text.contains(HallOfFame.DELETED_NAME), "usunięte konto")
	assert_true(text.contains("trofeum zwycięzcy"), "trofeum zwycięzcy")
	assert_eq(hall.age, -1, "bez epoki")
	return true


## Obóz ataku (#834, ADR 0110, ADR 0232, #400): bez zwiadu obóz u dołu mapy, po udanym zwiadzie wybór dla obu grup fal, na bocie jeden.
func test_start_entry() -> bool:
	var e := _find(WikiText.entries(S.CLASSES), "Obóz ataku")
	assert_true(e != null, "hasło Obóz ataku")
	var text := _text(e)
	assert_true(text.contains("Bez zwiadu cała armia rozbija obóz u dołu mapy"), "bez zwiadu bez wyboru")
	assert_true(text.contains("Udany zwiad pozwala wybrać obóz"), "wybór po udanym zwiadzie")
	assert_true(text.contains("osobno dla fal 1 i 3 i osobno dla fal 2 i 4") and text.contains("z tego samego obozu co fale 1 i 3"),
			"obóz zależy od fali (ADR 0171, ADR 0232)")
	assert_true(text.contains("bez pustej w środku"), "fale po kolei (ADR 0172)")
	assert_true(text.contains("własne rozkazy") and text.contains("tylko w tej samej fali"), "rozkazy każdej fali (ADR 0176)")
	assert_true(text.contains("zamku-bocie jest jeden obóz"), "na bocie jeden obóz")
	assert_true(text.contains("pas dzikiego terenu") and text.contains("Nie wolno tam budować"), "pas bez zabudowy (#1364)")
	assert_eq(e.age, -1, "bez epoki")
	return true


## Mgła w planie ataku (#1323): dotknięcie daje punkt trasy, cel w ciemno przez koniec strzałki, a plan nie zdradza budynków.
func test_fog_plan_entry() -> bool:
	var e := _find(WikiText.entries(S.CLASSES), "Mgła w planie ataku")
	assert_true(e != null, "hasło Mgła w planie ataku")
	if e == null:
		return true
	var text := _text(e)
	assert_true(text.contains("każda zakryta kratka lądu działa jak trawa"), "punkt trasy pod mgłą")
	assert_true(text.contains("przeciągnij koniec strzałki"), "cel w ciemno")
	assert_true(text.contains("najbliższe wolne miejsce"), "postój przesuwa się w bitwie")
	assert_eq(e.age, -1, "bez epoki")
	return true


## Zaopatrzenie armii (#1376, ADR 0243): liczby z ArmySupply w haśle reguł.
func test_army_supply_entry() -> bool:
	var e := _find(WikiText.entries(S.CLASSES), "Zaopatrzenie armii")
	assert_true(e != null, "hasło Zaopatrzenie armii")
	var text := _text(e)
	assert_true(text.contains("potrzebuje 50%"), "zapotrzebowanie")
	assert_true(text.contains("zostaje 300 sztuk"), "zapas")
	assert_true(text.contains("o 10% krócej"), "premia")
	return true


## Utrzymanie machin (#535, ADR 0146): stawki z SiegeUpkeep w haśle reguł, a w hasłach machin zdanie bez liczb.
func test_siege_upkeep_entry() -> bool:
	var e := _find(WikiText.entries(S.CLASSES), "Utrzymanie machin")
	assert_true(e != null, "hasło Utrzymanie machin")
	var text := _text(e)
	assert_true(text.contains("1 za sztukę (Taran"), "małe po 1")
	assert_true(text.contains("3 za sztukę (Mangonela"), "duże po 3")
	assert_true(text.contains("najwyżej za 7 dób"), "limit dób")
	assert_true(text.contains("nie idzie do ataku, ale broni"), "nieopłacona broni")
	assert_true(text.contains("dotknij Opłać na Składzie wyprawy"), "opłata na żądanie (#1327)")
	assert_eq(e.age, -1, "bez epoki")
	var units := WikiText.entries(S.UNITS)
	assert_true(_text(_find(units, UnitTypes.unit_name(UnitTypes.Unit.TREBUCHET))).contains(WikiText.SIEGE_UNIT_TEXT),
			"Trebusz ma zdanie o utrzymaniu")
	assert_true(not _text(_find(units, UnitTypes.unit_name(UnitTypes.Unit.DIGGER))).contains(WikiText.SIEGE_UNIT_TEXT),
			"Kopacz nie płaci")
	return true


## Władcy (#871, ADR 0112): Kasztelan zawsze, draft top 4 od Złotej przez 48 h, wybór do końca sezonu, perki z Rulers.
func test_ruler_entry() -> bool:
	var e := _find(WikiText.entries(S.CLASSES), "Władcy")
	assert_true(e != null, "hasło Władcy")
	var text := _text(e)
	assert_true(text.contains("Kasztelan jest zawsze dostępny"), "Kasztelan")
	assert_true(text.contains("od Złotej") and text.contains("48 h"), "draft top 4")
	assert_true(text.contains("do końca sezonu"), "wybór bez zmiany")
	for id in Rulers.SEASONAL:
		assert_true(text.contains("%s: %s" % [Rulers.ruler_name(id), Rulers.innate_perk(id)]), "%s z perkiem" % id)
	assert_true(text.contains("w każdej bitwie") and text.contains("w ataku na gracza"), "gdzie działają perki (#872)")
	assert_eq(e.age, -1, "bez epoki")
	return true


## Dar władcy (#49, ADR 0119): raz na dobę online, seria 7 dni z powrotem do dnia 1, losowanie na serwerze, nadmiar
## przepada, przyspieszenie czeka na budowę.
func test_gift_entry() -> bool:
	var e := _find(WikiText.entries(S.CLASSES), "Dar władcy")
	assert_true(e != null, "hasło Dar władcy")
	var text := _text(e)
	assert_true(text.contains("Raz na dobę, online") and text.contains("o północy czasu polskiego"), "doba")
	assert_true(text.contains("Seria trwa %d dni" % LoginRewardNet.DAYS) and text.contains("do dnia 1"), "seria")
	assert_true(text.contains("Wynik losuje serwer"), "losowanie na serwerze")
	assert_true(text.contains("Nadmiar ponad pojemność przepada"), "nadmiar")
	assert_true(text.contains("do 7 dni"), "przyspieszenie czeka")
	assert_eq(e.age, -1, "bez epoki")
	return true


## Generał mówi, skąd się go bierze: unikalni z draftu top 4 (#826), reszta z Targu albo z Dworu.
func test_general_source() -> bool:
	for kind in Generals.count():
		var e := _find(WikiText.entries(S.GENERALS), Generals.NAMES[kind])
		assert_true(e != null, "hasło %s" % Generals.NAMES[kind])
		var want := WikiText.GENERAL_RECRUIT
		if Generals.is_unique(kind):
			want = WikiText.GENERAL_UNIQUE
		elif Generals.SHOP[kind]:
			want = WikiText.GENERAL_SHOP
		assert_true(_text(e).contains(want), "%s: źródło" % Generals.NAMES[kind])
	return true


## Hetman taboru (#111): hasło mówi, którzy strzelcy dostają premię; inni generałowie tego zdania nie mają.
func test_wagon_hetman_rule() -> bool:
	var entries := WikiText.entries(S.GENERALS)
	assert_true(_text(_find(entries, "Hetman taboru")).contains(WikiText.GENERAL_WAGON_HETMAN), "reguła przy Hetmanie")
	assert_true(not _text(_find(entries, "Kondotier")).contains(WikiText.GENERAL_WAGON_HETMAN), "nie przy Kondotierze")
	return true


## Rotmistrz najemny (#114): hasło wylicza lekką jazdę, a lista zgadza się z danymi bitwy.
func test_mercenary_captain_rule() -> bool:
	var entries := WikiText.entries(S.GENERALS)
	assert_true(_text(_find(entries, "Rotmistrz najemny")).contains(WikiText.GENERAL_MERCENARY_CAPTAIN), "reguła przy Rotmistrzu")
	assert_true(not _text(_find(entries, "Pułkownik jazdy")).contains(WikiText.GENERAL_MERCENARY_CAPTAIN), "nie przy Pułkowniku")
	for unit in Generals.LIGHT_CAVALRY:
		assert_true(WikiText.GENERAL_MERCENARY_CAPTAIN.contains(UnitTypes.unit_name(unit)), "lekka jazda: %d" % unit)
	return true


## Generałowie epoki VI (#117): hasła wyliczają te same budynki i jednostki co dane bitwy.
func test_age_vi_general_rules() -> bool:
	var entries := WikiText.entries(S.GENERALS)
	for kind: int in WikiText.GENERAL_RULES:
		assert_true(_text(_find(entries, Generals.NAMES[kind])).contains(WikiText.GENERAL_RULES[kind] as String), "reguła przy %d" % kind)
	for kind in Generals.COMMANDANT_KINDS:
		assert_true(WikiText.GENERAL_FORTRESS_COMMANDANT.contains(BuildingTypes.NAMES[kind]), "Komendant twierdzy: %d" % kind)
	for unit in Generals.FIELD_ARTILLERY:
		assert_true(WikiText.GENERAL_ARTILLERY_GENERAL.contains(UnitTypes.unit_name(unit)), "Generał artylerii: %d" % unit)
	for unit in Generals.GUARD_UNITS:
		assert_true(WikiText.GENERAL_GUARD_COLONEL.contains(UnitTypes.unit_name(unit)), "gwardia: %d" % unit)
	assert_true(_text(entries[-1]).contains(WikiText.GENERAL_HEADQUARTERS), "zakres perka Sztab")
	return true


## Tematy perków generałów (#1184): każdy generał podaje swój temat, a dział mówi o wyborze i opłacie za zmianę.
func test_general_perk_themes() -> bool:
	var entries := WikiText.entries(S.GENERALS)
	for e in entries.slice(0, Generals.count()):
		assert_true(_text(e).contains("Temat perków: "), "temat przy generale")
	var perks := _text(entries[-1])
	assert_true(perks.contains("Pierwszy wybór jest darmowy"), "opłata za zmianę")
	for t in Generals.THEME_NAMES.size():
		assert_true(perks.contains("%s: " % Generals.THEME_NAMES[t].capitalize()), "temat %s" % Generals.THEME_NAMES[t])
	return true


## Złoto z łupów PvP na poziom 3 (#1158): skąd się bierze, że pula jest wspólna i gdzie jest licznik.
func test_general_pvp_gold() -> bool:
	var perks := ""
	for e in WikiText.entries(S.GENERALS):
		perks += _text(e)
	assert_true(perks.contains("Poziomy od 3 wymagają też złota z łupów w atakach na graczy"), "wymóg złota z PvP")
	assert_true(perks.contains("wybiera drugi perk z tego samego tematu"), "drugi perk na poziomie 5 (#1264)")
	assert_true(perks.contains("Premia zaczyna się od pierwszego trafienia"), "kogo wzmacnia Taktyk (#1265)")
	assert_true(perks.contains("wspólna pula") and perks.contains("obrona jej nie zasila"), "pula i obrona")
	return true


## Jednostki od epoki I do IV, każda z treścią.
func test_units_sorted_by_age() -> bool:
	var last := 0
	for e in WikiText.entries(S.UNITS):
		assert_true(e.age >= last, "%s: epoki rosną" % e.title)
		last = e.age
		assert_true(e.body.size() >= 4, "%s: treść" % e.title)
	return true


## Hasło jednostki (decyzja właścicielki, #919): epoka, oddział i koszt miejsca z liczbami, ciąg produkcyjny,
## kogo bije i kto kontruje; liczby tylko w liniach oddziału i kosztu.
func test_unit_entry_numbers() -> bool:
	var archer := _text(_find(WikiText.entries(S.UNITS), UnitTypes.unit_name(U.ARCHER)))
	assert_true(archer.contains("Epoka I"), "epoka")
	assert_true(archer.contains("Oddział: do 10 miejsc po 20 ludzi, pełny to 200 ludzi."), "ludzie w oddziale")
	assert_true(archer.contains("Koszt miejsca: Żywność 15, Łuk 1, Strzały 30."), "koszt miejsca z towarami")
	assert_true(archer.contains("Łuk: Łukmistrz"), "łuk od Łukmistrza")
	assert_true(archer.contains("Strzały: Grotnik, z: Drewno, Kość, Pióra."), "strzały w epoce I bez żelaza")
	assert_true(archer.contains("Dobrze bije:") and archer.contains("Kontruje ją:"), "przewagi")
	var ram := _text(_find(WikiText.entries(S.UNITS), UnitTypes.unit_name(U.RAM)))
	assert_true(ram.contains("Oddział: do 10 sztuk."), "machina w sztukach")
	assert_true(ram.contains("Koszt sztuki: Drewno 60, Mokre skóry 2, Lina 1."), "koszt sztuki")
	var buckler := _text(_find(WikiText.entries(S.UNITS), UnitTypes.unit_name(U.BUCKLER_SWORDSMAN)))
	assert_true(buckler.contains("W zamku epoki IV zamiast tego: Miecz 1, Puklerz żelazny 1."), "koszt w epoce IV")
	var digits := RegEx.create_from_string("[0-9]")
	for e in WikiText.entries(S.UNITS):
		var tent := e.title == UnitTypes.unit_name(U.MEDIC_TENT)  # poza armią, bez oddziału (#642)
		var single := e.title == UnitTypes.unit_name(U.DRUMMER)  # sam w oddziale (#1091)
		assert_true((tent or _text(e).contains("Oddział: 1 miejsce" if single else "Oddział: do ")) and (_text(e).contains("Koszt miejsca: ")
				or _text(e).contains("Koszt sztuki: ")), "%s: oddział i koszt" % e.title)
		for line in e.body:
			if line.begins_with("Oddział:") or line.begins_with("Koszt ") or line.begins_with("W zamku epoki"):
				continue
			assert_true(digits.search(line.replace("Epoka", "")) == null, "%s: bez liczb poza kosztem: %s" % [e.title, line])
	return true


## Drzewce, bełty, salwa i wyborowy strzał mają dopiski w haśle jednostki, machiny są bez przewag klas.
func test_unit_special_counters() -> bool:
	var units := WikiText.entries(S.UNITS)
	assert_true(_text(_find(units, UnitTypes.unit_name(U.SPEARMAN))).contains("Drzewce"), "Włócznik: drzewce")
	assert_true(_text(_find(units, UnitTypes.unit_name(U.CROSSBOWMAN))).contains("przebija pancerz"), "Kusznik: bełt")
	assert_true(_text(_find(units, UnitTypes.unit_name(U.HAJDUK))).contains("Salwa"), "Hajduk: salwa (#961)")
	assert_true(_text(_find(units, UnitTypes.unit_name(U.GUARDSMAN))).contains("Drzewce"), "Gwardzista: partyzana to drzewce (#962)")
	assert_true(_text(_find(units, UnitTypes.unit_name(U.HUSSAR))).contains("Pikinier jej nie łamie"), "Husarz: szarży nie łamie Pikinier (#1254)")
	assert_true(_text(_find(units, UnitTypes.unit_name(U.KNIGHT))).contains("Pikinier ją łamie"), "Rycerz: szarżę łamie Pikinier (#1254)")
	assert_true(_text(_find(units, UnitTypes.unit_name(U.PIKEMAN))).contains("Łamie szarżę konnicy, poza husarią i kirasjerami."), "Pikinier: łamie szarżę poza husarią (#1254) i kirasjerami (#1088)")
	assert_true(_text(_find(units, UnitTypes.unit_name(U.CUIRASSIER))).contains("Pikinier jej nie łamie"), "Kirasjer: szarży nie łamie Pikinier (#1088)")
	var uhlan := _text(_find(units, UnitTypes.unit_name(U.UHLAN)))
	assert_true(uhlan.contains("Pikinier ją łamie") and uhlan.contains("Pościg") and not uhlan.contains("Strzał w ruchu"), "Ułan: szarża, pościg, bez strzału w ruchu (#1088)")
	var drummer := _text(_find(units, UnitTypes.unit_name(U.DRUMMER)))
	assert_true(drummer.contains("Bęben:") and drummer.contains("1 miejsce") and not drummer.contains("Dobrze bije"), "Dobosz: bęben, nie walczy (#1091)")
	var musketeer := _text(_find(units, UnitTypes.unit_name(U.MUSKETEER)))
	assert_true(musketeer.contains("Rozwija się z: %s." % UnitTypes.unit_name(U.ARQUEBUSIER)), "Muszkieter: następca Hakownika (#963)")
	assert_true(musketeer.contains("Salwa oddziału:"), "Muszkieter: salwa oddziału (#1001)")
	assert_true(not _text(_find(units, UnitTypes.unit_name(U.HAJDUK))).contains("Salwa oddziału"), "Hajduk ma tylko swoją salwę")
	assert_true(_text(_find(units, UnitTypes.unit_name(U.ARQUEBUSIER))).contains("Rozwija się w: %s." % UnitTypes.unit_name(U.MUSKETEER)),
			"Hakownik: rozwija się w Muszkietera (#963)")
	for pair: Array in [[U.FUSILIER, "Bagnet"], [U.MUSKETEER, "Bagnet"], [U.VOLTIGEUR, "Szyk rozproszony"], [U.GRENADIER, "Granat:"],
			[U.TWELVE_POUNDER, "Kartacze:"], [U.HOWITZER, "nigdy Donżon"], [U.HORSE_ARTILLERY, "Rozstawia się"], [U.ROCKETS, "Rozrzut:"],
			[U.MORTAR, "nigdy Donżon"], [U.CANNON_ROYAL, "Bastion"],
			[U.SAPPER, "podkopie Bastion"], [U.SAPPER, "Rozbraja pułapki"],
			[U.PETARDIER, "raz wysadza bramę"], [U.PETARDIER, "aż proch wyschnie"],
			[U.POWDER_MINER, "raz wysadza Kazamatę, Bastion albo mur"], [U.POWDER_MINER, "Kontrminy niszczą minę"],
			[U.PONTONEER, "dla ludzi i machin"]]:
		assert_true(_text(_find(units, UnitTypes.unit_name(pair[0] as int))).contains(pair[1] as String), "%s (#1087, #1089, #1090, #1260, #1261, #1262)" % pair[1])
	assert_true(_text(_find(units, UnitTypes.unit_name(U.SHARPSHOOTER))).contains("Wyborowy strzał: najpierw machiny oblężnicze i działa, potem strzelcy."),
			"Strzelec wyborowy: celuje w machiny i strzelców (#964)")
	assert_true(_text(_find(units, UnitTypes.unit_name(U.MOUNTED_CROSSBOWMAN))).contains("Strzał w ruchu: strzela w biegu, najpierw w strzelców."),
			"Strzelec konny: strzał w ruchu (#624)")
	var healer := _text(_find(units, UnitTypes.unit_name(U.BARBER_SURGEON)))
	assert_true(healer.contains("leczy najciężej rannego") and healer.contains("Kaplica"), "Cyrulik: leczenie i Kaplica (#470)")
	assert_true(not healer.contains("Kapliczka"), "Kapliczka go nie szkoli")
	var tent := _text(_find(units, UnitTypes.unit_name(U.MEDIC_TENT)))
	assert_true(tent.contains("Szpital") and tent.contains("spoza armii") and tent.contains("Złoto 25"), "Namiot medyka: Szpital, poza armią, złoto (#642)")
	assert_true(not tent.contains("Oddział:") and not tent.contains("Dobrze bije"), "namiot bez oddziału i bez walki")
	assert_true(_text(_find(units, UnitTypes.unit_name(U.RAM))).contains("bez przewag"), "Taran: machina")
	assert_true(_text(_find(units, UnitTypes.unit_name(U.TRACKER))).contains("Tylko zwiad"), "Tropiciel: zwiad")
	return true


## Budynek wytwórcy: co robi, z czego i dla kogo; budynek wojskowy: kogo szkoli.
func test_building_entries() -> bool:
	var buildings := WikiText.entries(S.BUILDINGS)
	var bowyer := _text(_find(buildings, BuildingTypes.name_of(K.BOWYER)))
	assert_true(bowyer.contains("Robi: Łuk"), "Łukmistrz robi łuki")
	assert_true(bowyer.contains(UnitTypes.unit_name(U.ARCHER)), "dla Łucznika")
	assert_true(bowyer.contains(WikiText.SHOW_KIND_TEXT), "Łukmistrz: podświetlenie rodzaju (#1224)")
	var hunter := _text(_find(buildings, BuildingTypes.name_of(K.HUNTER)))
	assert_true(hunter.contains("Dla wytwórców:") and hunter.contains(BuildingTypes.name_of(K.TANNERY)), "półprodukt")
	var seal := _text(_find(buildings, BuildingTypes.name_of(K.SEAL_HOUSE)))
	assert_true(seal.contains("luki w murach"), "Kasztelania: co robi")
	assert_true(seal.contains("Zniszczenia") and seal.contains("na złoto"), "Kasztelania: ruiny i odcinki bez Kontrmin (#711)")
	assert_true(seal.contains(WikiText.ONE_BUILDING_TEXT), "Kasztelania: jedna na zamek")
	var range_text := _text(_find(buildings, BuildingTypes.name_of(K.ARCHERY_RANGE)))
	assert_true(range_text.contains("Szkoli:") and range_text.contains(UnitTypes.unit_name(U.ARCHER)), "Strzelnica")
	var watch := _text(_find(buildings, BuildingTypes.name_of(K.WATCHTOWER)))
	assert_true(watch.contains("fale bez końca") and watch.contains(WikiText.STARTING_GROUP), "Strażnica: Oblężenie bez końca (ADR 0103)")
	assert_true(watch.contains(WikiText.WAVE_LIMIT_TEXT), "Strażnica: limit nagród za fale (#1156)")
	var market := _text(_find(buildings, BuildingTypes.name_of(K.MARKET)))
	assert_true(market.contains("zakładkach") and market.contains("pinezka"), "Targ: zakładki i pinezka (#860)")
	assert_true(market.contains("Wóz kupca") and market.contains("raz na wizytę") and market.contains("za obejrzenie reklamy"), "Targ: wóz kupca (#268)")
	assert_true(market.contains("złoto za pieniądze") and market.contains("z końcem sezonu") and market.contains("konta Google"), "Targ: paczki za pieniądze (#894)")
	assert_true(market.contains("przełącznik Wóz kupca"), "Targ: push o wozie i jego przełącznik (#1013)")
	assert_true(_text(_find(buildings, BuildingTypes.name_of(K.FORGE))).contains(WikiText.FOCUS_TEXT),
		"Kuźnia: skupienie produkcji (#981)")
	var herbalist := _text(_find(buildings, BuildingTypes.name_of(K.HERBALIST)))
	assert_true(herbalist.contains("Zioła") and herbalist.contains("Opatrunki") and herbalist.contains("Cyrulik"),
			"Zielarnia: towary i dla kogo (#470)")
	assert_true(not hunter.contains(WikiText.FOCUS_TEXT), "Chata łowczego ma jeden przepis, bez skupienia")
	var foundry := _text(_find(buildings, BuildingTypes.name_of(K.FOUNDRY)))
	assert_true(foundry.contains("podwaja żelazo") and foundry.contains("jedna na zamek"), "Odlewnia: ×2 żelaza (#960)")
	assert_true(foundry.contains("między 3×2 a 2×3"), "Odlewnia: obracanie 3×2 (#368)")
	assert_true(not seal.contains("2×3"), "budynek 2×2 bez obracania")
	var bastion := _text(_find(buildings, BuildingTypes.name_of(K.BASTION)))
	assert_true(bastion.contains("obraca grot") and bastion.contains("od szyi"), "Bastion: grot i szyja (#959)")
	assert_true(bastion.contains("Krzyżowy ogień (O17)") and bastion.contains("pod murem"), "Bastion: O17 (#959)")
	assert_true(bastion.contains("Wymaga badania: Szkoła włoska"), "Bastion: O14")
	for k: int in [K.PALISADE, K.GATE, K.TOWER, K.ROUND_TOWER, K.BASTION]:
		assert_true(_text(_find(buildings, BuildingTypes.name_of(k))).contains("Machikuły (O9)"), "machikuły w haśle (#445)")
	assert_true(bastion.contains("Kot i Wóz wojenny osłaniają"), "osłony przed machikułami (ADR 0187)")
	assert_true(not _text(_find(buildings, BuildingTypes.name_of(K.RAMPART))).contains("Machikuły"), "Wał bez machikuł")
	assert_true(not bastion.contains("między 3×2 a 2×3"), "Bastion nie obraca się jak 3×2")
	var water := _text(_find(buildings, BuildingTypes.name_of(K.WATER_MOAT)))
	assert_true(water.contains("odsłonięty") and water.contains("Na kładce Cieśli"), "Fosa zalewowa: premia za poziom (#1271)")
	var sluice := _text(_find(buildings, BuildingTypes.name_of(K.SLUICE)))
	assert_true(sluice.contains("bokiem przy Fosie zalewowej") and sluice.contains("nie strzela") \
			and sluice.contains("Kładka Cieśli") and sluice.contains("Muszkieter"),
			"Śluza: miejsce, mokry proch, kontra i jednostki (#1273)")
	var barbican := _text(_find(buildings, BuildingTypes.name_of(K.BARBICAN)))
	assert_true(barbican.contains("przed Bramą, od zewnątrz") and barbican.contains("Taran najpierw") \
			and barbican.contains("szyją") and barbican.contains("dopóki brama stoi"),
			"Barbakan: miejsce, Taran i szyja (#615)")
	var covered := _text(_find(buildings, BuildingTypes.name_of(K.COVERED_WAY)))
	assert_true(covered.contains("dotykać fosy bokiem") and covered.contains("Na kratce stoi dwóch")
			and covered.contains("Odwrót do donżonu wycofują się przez bramę") and covered.contains("Nie da się jej zburzyć"),
			"Droga kryta: miejsce, strzelcy, odwrót (#1257)")
	var ravelin := _text(_find(buildings, BuildingTypes.name_of(K.RAVELIN)))
	assert_true(ravelin.contains("grot sam patrzy od Dworu") and ravelin.contains("kule wroga słabiej biją Mur, Bramę i baszty")
			and ravelin.contains("Gdy padnie, osłona znika") and ravelin.contains("Prochowni") and ravelin.contains("od V.5 na 3")
			and ravelin.contains("Wymaga badania: Rawelin"), "Rawelin: miejsce, osłona, działo, limit i badanie (#1256)")
	# obrona epoki VI (#1085, ADR 0180)
	for row: Array in [[K.GLACIS, "odsłonięty", "Glacis"], [K.CASEMATE, "z każdej strony", "Kazamaty sklepione"],
			[K.REDOUBT, "bez Prochowni", "Reduty"], [K.LUNETTE, "grot sam patrzy od Dworu", "Reduty"]]:
		var text := _text(_find(buildings, BuildingTypes.name_of(row[0] as int)))
		assert_true(text.contains(row[1] as String) and text.contains("Wymaga badania: %s" % row[2]),
				"%s: reguła i badanie (#1085)" % BuildingTypes.name_of(row[0] as int))
	for kind: int in [K.CASEMATE, K.LUNETTE]:
		assert_true(_text(_find(buildings, BuildingTypes.name_of(kind))).contains("gotow") \
				and _text(_find(buildings, BuildingTypes.name_of(kind))).contains("Prochowni"),
				"%s: działa potrzebują Prochowni (#1085)" % BuildingTypes.name_of(kind))
	var store := _text(_find(buildings, BuildingTypes.name_of(K.WAREHOUSE)))
	assert_true(store.contains("raz na dobę chroni przez 8 h 60% zapasów przed łupem zamiast 50%"),
			"Magazyn: ochrona za reklamę (ADR 0144)")
	assert_true(store.contains("5/6/7/8/9/10 w epokach od I do VI") and store.contains("ruiny"), "Magazyn: limit (#1025)")
	var hut := _text(_find(buildings, BuildingTypes.name_of(K.LUMBER_HUT)))
	assert_true(hut.contains("4/6/8/10/12/14") and hut.contains("rozbiórka zwalnia"), "Chata drwala: limit (#1025)")
	assert_true(hut.contains("najwyżej 4 miejsca") and hut.contains("300 Zł, 800 Zł, 1500 Zł, 2500 Zł") and hut.contains("do końca sezonu"),
			"Chata drwala: miejsca za złoto (#1025)")
	assert_true(not seal.contains("Limit tych budynków"), "budynek bez limitu bez tej reguły")
	var forge := _text(_find(buildings, BuildingTypes.name_of(K.FORGE)))
	assert_true(forge.contains("najwyżej 4 takich budynków, w każdej epoce") and forge.contains("300 Zł, 800 Zł"),
			"Kuźnia: limit wytwórców i miejsca za złoto (ADR 0150)")
	assert_true(not forge.contains("Limit tych budynków rośnie"), "Kuźnia: limit nie rośnie z epoką")
	assert_true(not foundry.contains("takich budynków"), "Odlewnia dział: jedna na zamek, bez limitu wytwórców")
	var workshop := _text(_find(buildings, BuildingTypes.name_of(K.SIEGE_WORKSHOP)))
	assert_true(workshop.contains("limit pułapek w obronie o 1, najwyżej o 5"), "Warsztat: limit pułapek (#1120)")
	var quarters := _text(_find(buildings, BuildingTypes.name_of(K.BARRACKS)))
	assert_true(quarters.contains("podnosi limit armii o 4 miejsca"), "Kwatery: miejsca w armii (ADR 0168)")
	for kind: int in [K.WARBAND_HOUSE, K.ARCHERY_RANGE, K.STABLE]:
		assert_true(_text(_find(buildings, BuildingTypes.name_of(kind))).contains("podnosi limit armii o 2 miejsca"),
				"%s: miejsca w armii" % BuildingTypes.name_of(kind))
	assert_true(not workshop.contains("limit armii"), "Warsztat bez miejsc w armii")
	var scouts := _text(_find(buildings, BuildingTypes.name_of(K.SCOUT_HOUSE)))
	assert_true(scouts.contains("otwiera Zwiady") and scouts.contains("przy portrecie"), "Stanica zwiadu: ekran Zwiady i oko")
	assert_true(scouts.contains("Raport starcza na jeden atak"), "Stanica zwiadu: raport zużywa się w ataku")
	assert_true(scouts.contains("Raport o graczu jest ważny dobę"), "Stanica zwiadu: ważność raportu o graczu")
	assert_true(scouts.contains("talon") and scouts.contains("pewny sukces") and scouts.contains("wraca do skarbca"),
			"Chata tropicieli: talon na zwiad (ADR 0144)")
	assert_true(scouts.contains("o 1% zamku więcej") and scouts.contains("najwyżej 80%"), "Stanica zwiadu: zasięg z poziomem (#392)")
	for kind: int in [K.SCOUT_HOUSE, K.SIGNAL_TOWER]:
		assert_true(_text(_find(buildings, BuildingTypes.name_of(kind))).contains("W zamku stoi tylko jeden taki budynek"),
				"%d: jeden na zamek (#392)" % kind)
	assert_true(scouts.contains("Ostatnio zwiadowany gracz stoi pierwszy"), "Chata tropicieli: cel zwiadu w Wyprawie (ADR 0162)")
	var mine := _text(_find(buildings, BuildingTypes.name_of(K.ORE_MINE)))
	assert_true(mine.contains("Odlewnia dział podwaja"), "Kopalnia rudy: reguła Odlewni (#960)")
	assert_true(not mine.contains("Budynek złota"), "Kopalnia rudy to nie budynek złota")
	var gold_mine := _text(_find(buildings, BuildingTypes.name_of(K.GOLD_MINE)))
	assert_true(gold_mine.contains("3 poziomy na epokę Dworu") and gold_mine.contains("kosztuje też złoto"),
			"Kopalnia złota: budynek złota (#1036)")
	assert_true(gold_mine.contains("co 24 h") and gold_mine.contains("od 3 co 8 h") and gold_mine.contains("+1 Zł na cykl"),
			"Kopalnia złota: cykle (#1036)")
	assert_true(gold_mine.contains("wspólnej z Poborcą") and gold_mine.contains("mieści 7 dób"), "Kopalnia złota: skrzynia")
	assert_true(gold_mine.contains("Wymaga badania: Kopalnia złota"), "Kopalnia złota: G30")
	assert_true(gold_mine.contains("Odlewnia złota dokłada 1 Zł") and gold_mine.contains("daje 3 Zł zamiast 2"),
			"Kopalnia złota: premia Odlewni (#1038)")
	var gold_foundry := _text(_find(buildings, BuildingTypes.name_of(K.GOLD_FOUNDRY)))
	assert_true(gold_foundry.contains("Epoka II") and gold_foundry.contains("3 poziomy na epokę Dworu"),
			"Odlewnia złota: epoka II, budynek złota (#1038)")
	assert_true(gold_foundry.contains("daje 3 Zł zamiast 2") and gold_foundry.contains("zamyka cykl Kopalni"),
			"Odlewnia złota: premia i zamknięcie cyklu")
	assert_true(gold_foundry.contains("Wymaga badania: Złotnictwo"), "Odlewnia złota: G31")
	assert_eq(TechTree.tech_name(BuildConfig.MINT_LEVEL_TECHS[0]), BuildingTypes.MINT_NAME,
			"hasło mówi o badaniu o tej samej nazwie co Mennica")
	assert_true(gold_foundry.contains("Od poziomu III.1 (epoka III) Odlewnia staje się Mennicą, a przebudowa wymaga badania o tej samej nazwie")
			and gold_foundry.contains("Kopalnia daje 4 Zł") and gold_foundry.contains("rośnie dalej z Dworem"),
			"Odlewnia złota: Mennica z G32 i premia 2 Zł (#1039)")
	assert_true(gold_mine.contains("staje się Mennicą") and gold_mine.contains("dokłada 2 Zł"), "Kopalnia złota: Mennica")
	assert_true(gold_mine.contains("mieści 7 dób, a z gotowym Kantorem 10"), "Kopalnia złota: skrzynia z Kantorem (#1040)")
	var collector := _text(_find(buildings, BuildingTypes.name_of(K.TAX_COLLECTOR)))
	var exchange := _text(_find(buildings, BuildingTypes.name_of(K.EXCHANGE)))
	assert_true(exchange.contains("Epoka IV") and exchange.contains("3 poziomy na epokę Dworu"),
			"Kantor: epoka IV, budynek złota (#1040)")
	assert_true(exchange.contains("z 7 do 10 dób") and exchange.contains("zostaje do odbioru"),
			"Kantor: pojemność skrzyni i zasada zmiany")
	assert_true(exchange.contains("Wymaga badania: Bankowość") and not exchange.contains("ostatniego w epoce IV"), "Kantor: G33")
	assert_eq(TechTree.tech_name(BuildConfig.BANK_LEVEL_TECHS[0]), "Bank i weksle", "hasło mówi o badaniu G15")
	for entry: String in [exchange, gold_mine, collector]:
		assert_true(entry.contains("Od poziomu V.1 (epoka V) Kantor staje się Bankiem, a przebudowa wymaga badania Bank i weksle")
				and entry.contains("Bank dokłada 20% złota") and entry.contains("(+10% podatku i Bank to +30%)")
				and entry.contains("bierze tylko 90% złota"), "Bank w hasłach Kantora, Kopalni i Poborcy (#1041)")
	assert_true(_text(_find(buildings, BuildingTypes.name_of(K.MANOR))).contains(
			"skraca budowę i ulepszanie budynków, także Dworu, o 10%, a Manufaktury (epoka V) dokładają 3%"),
			"Cechy i Manufaktury w haśle Dworu (#1249, #1251)")
	for entry: String in [gold_mine, collector]:
		assert_true(entry.contains("Prawo targowe (epoka III) dokłada 2% złota"), "Prawo targowe w hasłach Kopalni i Poborcy (#449)")
	assert_true(collector.contains("0% / +5% / +10%") and collector.contains("(+10% to -10)")
			and collector.contains("po 24 h"), "Poborca: podatek z danych (#1037)")
	assert_true(collector.contains("przeciwnik wylosował twój zamek"), "Poborca: stawka z chwili losowania przeciwnika")
	var trophy := _find(buildings, BuildingTypes.name_of(K.TROPHY))
	assert_true(trophy != null, "hasło Trofeum sezonu (#822)")
	var text := _text(trophy)
	assert_true(text.contains("zakładki Trofea") and text.contains("bez kosztu"), "skąd i za ile")
	assert_true(text.contains("trofeum zwycięzcy z cyfrą miejsca"), "wariant zwycięzcy (#877)")
	assert_true(text.contains("nie jest celem") and text.contains("do kolekcji"), "bitwa i rozbiórka")
	assert_eq(trophy.age, -1, "bez epoki")
	return true


## Towar: kto robi, z czego, kto bierze; epoka z najwcześniejszego przepisu.
func test_good_entries() -> bool:
	var goods := WikiText.entries(S.GOODS)
	var leather := _text(_find(goods, GoodsConfig.NAMES[G.LEATHER]))
	assert_true(leather.contains("Robi: Garbarnia") and leather.contains("Surowe skóry"), "skóra z Garbarni")
	assert_true(leather.contains("Biorą wytwórcy:"), "skórę biorą wytwórcy")
	assert_true(not leather.contains("Biorą jednostki"), "żadna jednostka nie bierze skóry wprost")
	for section in WikiText.SECTION_NAMES.size():
		for e in WikiText.entries(section):
			assert_true(not _text(e).contains("—"), "%s: font nie ma pauzy" % e.title)
	assert_eq(WikiText.good_age(G.BOW), 0, "łuk od epoki I")
	assert_eq(WikiText.good_age(G.IRON), 2, "żelazo od epoki III")
	assert_eq(WikiText.good_age(G.BOLT), 2, "bełty od epoki III (Grotnik poz. 11)")
	assert_eq(WikiText.good_age(G.POWDER), 3, "proch od epoki IV")
	return true


## Klasy: przewagi z tabeli ADVANTAGE i jednostki klasy.
func test_class_entries() -> bool:
	var classes := WikiText.entries(S.CLASSES)
	assert_true(_find(classes, "Wikingowie") == null, "bez wikinga nie ma hasła Wikingowie do sprzedaży (#1217)")
	var ranged := _text(_find(classes, "Klasa strzelecka"))
	assert_true(ranged.contains("Dobrze bije: lekka, ciężka"), "strzelcy biją lekką i ciężką")
	assert_true(ranged.contains("Kontruje ją: lekka, szybka"), "strzelców kontrują lekka i szybka")
	assert_true(ranged.contains(UnitTypes.unit_name(U.ARCHER)), "Łucznik w klasie strzeleckiej")
	assert_true(_find(classes, "Inżynieria") != null and _find(classes, "Drzewce") != null, "inżynieria i drzewce")
	var charge := _text(_find(classes, "Szarża"))
	assert_true(charge.contains(UnitTypes.unit_name(U.PIKEMAN)) and charge.contains(UnitTypes.unit_name(U.HUSSAR)), "hasło Szarża: Pikinier i Husarz (#1254)")
	assert_true(_text(_find(classes, "Inżynieria")).contains("Kurtynę ziemną (O15)"), "kule a Kurtyna ziemna (#958)")
	var volley := _text(_find(classes, "Salwa"))
	assert_true(volley.contains(UnitTypes.unit_name(U.HAJDUK)) and volley.contains("Ostrzału"), "hasło Salwa z Hajdukiem (#961)")
	var squad_volley := _text(_find(classes, "Salwa oddziału"))
	assert_true(squad_volley.contains(UnitTypes.unit_name(U.MUSKETEER)) and squad_volley.contains(UnitTypes.unit_name(U.FUSILIER)),
			"hasło Salwa oddziału z Muszkieterem i Fizylierem (#1001)")
	# piechota epoki VI (#1087): bagnet, szyk rozproszony, granaty i kolumna szturmowa
	for pair: Array in [["Bagnet", U.FUSILIER], ["Szyk rozproszony", U.VOLTIGEUR], ["Granaty", U.GRENADIER]]:
		assert_true(_text(_find(classes, pair[0] as String)).contains(UnitTypes.unit_name(pair[1] as int)), "hasło %s z jednostką" % pair[0])
	# artyleria epoki VI (#1089): rozstawianie, kartacze, Bombardowanie i rozrzut
	for pair: Array in [["Rozstawianie dział", "4 s"], ["Kartacze", "Działo 12-funtowe"], ["Bombardowanie", "Donżonu nie można wskazać"],
			["Rakiety", "do 2 kratek"]]:
		assert_true(_text(_find(classes, pair[0] as String)).contains(pair[1] as String), "hasło %s" % pair[0])
	assert_true(_text(_find(classes, "Kolumna szturmowa")).contains("wyższym morale"), "hasło Kolumna szturmowa")
	assert_true(_text(_find(classes, "Bęben w bitwie")).contains(UnitTypes.unit_name(U.DRUMMER)), "hasło Bęben w bitwie (#1091)")
	var helpers := _text(_find(classes, "Pomocnicy oddziałów"))
	for unit: int in BattleConfig.HELPERS:
		assert_true(helpers.contains(UnitTypes.unit_name(unit)), "hasło Pomocnicy oddziałów: %s (#1343)" % UnitTypes.unit_name(unit))
	assert_true(helpers.contains("Machina czeka na niego na brzegu"), "Pomocnicy oddziałów: most Pontoniera (#1090)")
	var hunt := _text(_find(classes, "Pościg za strzelcami"))
	assert_true(hunt.contains(UnitTypes.unit_name(U.UHLAN)) and hunt.contains(UnitTypes.unit_name(U.MOUNTED_CROSSBOWMAN)), "hasło Pościg za strzelcami (#1088)")
	var harrier := _text(_find(classes, "Strzał w ruchu"))
	assert_true(harrier.contains(UnitTypes.unit_name(U.MOUNTED_CROSSBOWMAN)) and harrier.contains("najpierw strzelców")
			and harrier.contains("drzewce"), "hasło Strzał w ruchu ze Strzelcem konnym (#624)")
	var caracole := _text(_find(classes, "Karakol"))
	assert_true(caracole.contains(UnitTypes.unit_name(U.REITER)) and caracole.contains("odjeżdża od celu")
			and caracole.contains("drzewce"), "hasło Karakol z Rajtarem (#965)")
	assert_true(_text(_find(WikiText.entries(S.UNITS), UnitTypes.unit_name(U.REITER))).contains("Karakol"),
			"Rajtar: karakol w haśle jednostki (#965)")
	var dismount := _text(_find(classes, "Zsiadanie"))
	assert_true(dismount.contains(UnitTypes.unit_name(U.DRAGOON)) and dismount.contains("zsiada")
			and dismount.contains("drzewce"), "hasło Zsiadanie z Dragonem (#1255)")
	assert_true(_text(_find(WikiText.entries(S.UNITS), UnitTypes.unit_name(U.DRAGOON))).contains("Zsiadanie"),
			"Dragon: zsiadanie w haśle jednostki (#1255)")
	var sniper := _text(_find(classes, "Wyborowy strzał"))
	assert_true(sniper.contains(UnitTypes.unit_name(U.SHARPSHOOTER)) and sniper.contains("najpierw w machiny oblężnicze i działa")
			and sniper.contains("w ataku i w obronie"), "hasło Wyborowy strzał ze Strzelcem wyborowym (#964)")
	assert_true(sniper.contains(UnitTypes.unit_name(U.RAM)) and sniper.contains(UnitTypes.unit_name(U.BOMBARD))
			and not sniper.contains(UnitTypes.unit_name(U.CARPENTER)) and not sniper.contains(UnitTypes.unit_name(U.MINER)),
			"machiny Strzelca wyborowego bez Cieśli i Górnika (#964)")
	var healing := _text(_find(classes, "Leczenie w bitwie"))
	assert_true(healing.contains("jeden Cyrulik") and healing.contains("Nie leczy Cyrulików, machin"), "hasło Leczenie w bitwie (#470)")
	var wounded := _text(_find(classes, "Ranni po bitwie"))
	assert_true(wounded.contains("Zielarstwo") and wounded.contains("Namiot medyka") and wounded.contains("przepada")
			and wounded.contains("Szpital rozbudowany do epoki IV"),
			"hasło Ranni po bitwie (#642, #617)")
	var targets := _text(_find(classes, "Cele w ataku"))
	assert_true(targets.contains("basztę") and targets.contains("Gospodarki albo Wytwórców")
			and targets.contains("zobaczą donżon") and targets.contains("w połowie bitwy"),
			"hasło Cele w ataku: baszta, Gospodarka i Wytwórcy, donżon (ADR 0185, ADR 0197)")
	assert_true(targets.contains("idą prosto na donżon"), "hasło Cele w ataku: od połowy bitwy donżon (ADR 0257)")
	var end := _text(_find(classes, "Koniec bitwy"))
	assert_true(end.contains("10 s") and end.contains("3:08") and end.contains("polegną") and end.contains("ucieka"),
			"hasło Koniec bitwy: zdobycie, czas, polegli i odwrót (#1155)")
	assert_true(end.contains("Pomiń") and end.contains("za 5 Zł") and end.contains("2 min") and end.contains("armia wraca"),
			"hasło Koniec bitwy: Pomiń z wynikiem z serwera (ADR 0251)")
	var morale := _text(_find(classes, "Morale"))
	assert_true(morale.contains("Poniżej 30") and morale.contains("Kodeks rycerski") and morale.contains("co najmniej 40")
			and morale.contains("75%"), "hasło Morale z Kodeksem rycerskim (#606)")
	assert_true(morale.contains("Chorągwie") and morale.contains("+10 morale") and morale.contains("W obronie nie działa"),
			"hasło Morale z Chorągwiami (#609)")
	assert_true(morale.contains("Charyzma") and morale.contains("+%d morale" % RulerPerks.CHARISMA_MORALE)
			and morale.contains("+%d morale na start" % RulerPerks.CHARISMA_ATTACK_MORALE), "hasło Morale z Charyzmą (#644)")
	assert_true(morale.contains("Żelazna dyscyplina") and morale.contains("poniżej %d morale" % RulerPerks.DISCIPLINE_ROUT),
			"hasło Morale z Żelazną dyscypliną (#47)")
	var manor := _text(_find(WikiText.building_entries(), BuildingLook.own_full_name(BuildingTypes.Kind.MANOR)))
	assert_true(manor.contains("dwie rzeczy naraz") and manor.contains("zostało więcej czasu"), "Drugi plac budowy w haśle Dworu (#1250)")
	assert_true(manor.contains("dwa badania naraz") and manor.contains("nie czekają w kolejce"), "Kwatermistrzostwo w haśle Dworu (#1253)")
	var market := _text(_find(WikiText.building_entries(), BuildingLook.own_full_name(BuildingTypes.Kind.MARKET)))
	assert_true(market.contains("Skrócenia budowy") and market.contains("w zakładce " + ShopPanel.TAB_LABELS[ShopPanel.Tab.TIME]),
			"zakładka Czas w haśle Targu")
	var staff := _text(_find(WikiText.building_entries(), BuildingLook.own_full_name(BuildingTypes.Kind.HEADQUARTERS)))
	assert_true(staff.contains("Szkoli: Dobosz, Minier, Pontonier") and staff.contains("bada Specjalne"), "hasło Sztabu (#1086, #1090)")
	var tavern := _text(_find(WikiText.building_entries(), BuildingLook.own_full_name(BuildingTypes.Kind.TAVERN)))
	assert_true(tavern.contains(WikiText.COURAGE_TEXT), "odwaga w haśle Karczmy (#525)")
	assert_true(_text(WikiText.morale_entry()).contains(WikiText.COURAGE_TEXT), "odwaga w haśle Morale (#525)")
	for kind: int in [BuildingTypes.Kind.WAREHOUSE, BuildingTypes.Kind.CASEMATE_STORE]:
		var store := _text(_find(WikiText.building_entries(), BuildingLook.own_full_name(kind)))
		assert_true(store.contains("chroni 50% zapasów") and store.contains("chroniony 65%") and store.contains("chroni 70% i o 2%"),
				"ochrona zapasów w haśle %d (#1086)" % kind)
	var horns := _text(_find(classes, "Rogi bojowe"))
	assert_true(horns.contains("o 20%") and horns.contains("Rezerwa, Wypad konnicy i Na machiny") and horns.contains("W ataku nie działa"),
			"hasło Rogi bojowe (#1250)")
	var mines := _text(_find(classes, "Kontrminy"))
	assert_true(mines.contains("do 5 kratek") and mines.contains("Górnikom i Saperom") and mines.contains("rani kopiących")
			and mines.contains("ani zaminować"), "hasło Kontrminy (#1263, #1090)")
	for unit in UnitTypes.count():
		assert_eq("\n".join(WikiText.counter_lines(unit)).contains("Kontrminy:"), unit in [U.MINER, U.SAPPER],
				"wiersz Kontrmin: %s" % UnitTypes.unit_name(unit))
	var drill := _text(_find(classes, "Musztra"))
	assert_true(drill.contains("o 15%") and drill.contains("Podkopu") and drill.contains("W obronie nie działa"), "hasło Musztra (#1252)")
	assert_true(_text(_find(classes, "Ranni po bitwie")).contains("Chirurgia polowa"), "ranni: Chirurgia polowa (#794)")
	assert_true(_text(_find(classes, "Obóz ataku")).contains("Ordre de bataille"), "fale: Ordre de bataille (#794)")
	assert_true(_text(_find(classes, "Oddział i ludzie")).contains("Intendentura"), "szkolenie: Intendentura (#794)")
	var legacy := _text(_find(classes, "Dziedzictwo"))
	assert_true(legacy.contains(UnitTypes.unit_name(U.HARCOWNIK)), "Harcownik w dziedzictwie (#817)")
	assert_true(legacy.contains("najwyżej %d" % UnitTypes.MAX_LEGACY_SQUADS), "limit oddziałów dziedzictwa")
	assert_true(legacy.contains("Stalowa, Złota i Cesarska"), "trzy ligi Harcownika (ADR 0113)")
	assert_true(legacy.contains(Hud.VETERANS_LABEL) and legacy.contains("Donżonu"), "Kwatera weteranów na karcie Donżonu")
	assert_true(legacy.contains("proporzec") and legacy.contains("Skarbcu"), "proporzec według wyboru w Skarbcu (#832)")
	var squad := _text(_find(classes, "Oddział i ludzie"))
	assert_true(squad.contains("do %d miejsc" % RecruitmentConfig.SQUAD_SIZE), "miejsca w oddziale (#862)")
	assert_true(squad.contains("strzelecka 20") and squad.contains("lekka 15") and squad.contains("szybka 5")
			and squad.contains("inżynieria 2") and squad.contains("w sztukach"), "ludzie na miejsce według klasy (#862)")
	assert_true(squad.contains("Łuczników to 200 ludzi, a pół oddziału 100"), "oddział skaluje się liniowo (#862)")
	assert_true(squad.contains("Limit armii i Garnizon liczą miejsca"), "limit w miejscach (ADR 0121)")
	assert_true(squad.contains("razem mieszczą się w %d miejscach" % RecruitmentConfig.SQUAD_SIZE)
			and squad.contains(RecruitPanel.MERGE_LABEL)
			and squad.contains("za %d " % RecruitmentConfig.MERGE_FOOD), "łączenie oddziałów na ekranie Wojsko za żywność")
	assert_true(squad.contains(RecruitPanel.SPLIT_LABEL) and squad.contains("na pół za darmo"),
			"dzielenie oddziału na ekranie Wojsko (#1299)")
	assert_true(squad.contains(RecruitPanel.DISBAND_LABEL) and squad.contains("bez zwrotu kosztu"),
			"rozwiązywanie oddziału na ekranie Wojsko (ADR 0253)")
	var keep := _text(_find(WikiText.building_entries(), BuildingTypes.name_of(BuildingTypes.Kind.KEEP)))
	assert_true(keep.contains("Kwaterę weteranów"), "opis Donżonu wspomina Kwaterę (#817)")
	assert_true(keep.contains(UnitTypes.unit_name(U.HARCOWNIK)), "Donżon szkoli Harcownika")
	return true


## Zakładki mieszczą się nad panelem między wstęgą „Wiki” a prawym rogiem i nie zachodzą na siebie.
func test_tabs_fit() -> bool:
	var box := WikiPanel.panel_rect(VIEW, LEFT, RIGHT)
	var ribbon := PixelUi.ribbon_rect(box, WikiPanel.TITLE)
	var prev := ribbon.end.x
	for k in WikiText.SECTION_NAMES.size():
		var r := WikiPanel.tab_rect(k, RIGHT)
		assert_true(r.position.x > prev, "%s za poprzednią" % WikiText.SECTION_NAMES[k])
		assert_true(r.size.y >= 12 and r.size.x >= 12, "cel dotyku")
		prev = r.end.x
	assert_true(prev <= RIGHT, "w ekranie")
	return true


## Cele dotyku: zakładka, wiersz hasła, strzałki tylko przy przewijaniu, Wróć.
func test_targets() -> bool:
	var T := WikiPanel.Target
	assert_eq(WikiPanel.target_at(WikiPanel.tab_rect(2, RIGHT).get_center(), VIEW, LEFT, RIGHT, false, 50, 0),
			T.TAB + 2, "zakładka Klasy")
	var row := WikiPanel.row_rect(1, LEFT, RIGHT).get_center()
	assert_eq(WikiPanel.target_at(row, VIEW, LEFT, RIGHT, false, 50, 10), T.ROW + 11, "wiersz z przewinięciem")
	assert_eq(WikiPanel.target_at(row, VIEW, LEFT, RIGHT, true, 50, 0), T.NONE, "w haśle bez wierszy")
	var up := WikiPanel.up_rect(RIGHT).get_center()
	assert_eq(WikiPanel.target_at(up, VIEW, LEFT, RIGHT, false, 50, 0), T.UP, "strzałka przy długiej liście")
	assert_eq(WikiPanel.target_at(up, VIEW, LEFT, RIGHT, false, 2, 0), T.NONE, "krótka lista bez strzałek")
	assert_eq(WikiPanel.target_at(WikiPanel.close_rect(VIEW, RIGHT).get_center(), VIEW, LEFT, RIGHT, true, 0, 0),
			T.CLOSE, "Wróć")
	return true


## Wróć w haśle wraca do listy, a z listy zamyka Wiki; zakładka zmienia dział i zeruje przewinięcie.
func test_navigation() -> bool:
	var p := WikiPanel.new()
	var closed := [false]
	p.closed.connect(func() -> void: closed[0] = true)
	p.open(1)
	assert_eq(p.tab, S.UNITS, "start na Jednostkach")
	p.activate(WikiPanel.Target.ROW + 3)
	assert_eq(p.open_index, 3, "hasło otwarte")
	p.activate(WikiPanel.Target.CLOSE)
	assert_eq(p.open_index, -1, "Wróć do listy")
	assert_true(not closed[0], "Wiki dalej otwarta")
	p.scroll = 5
	p.activate(WikiPanel.Target.TAB + S.GOODS)
	assert_eq(p.tab, S.GOODS, "dział Towary")
	assert_eq(p.scroll, 0, "od góry")
	p.activate(WikiPanel.Target.CLOSE)
	assert_true(closed[0] and not p.visible, "Wróć z listy zamyka")
	p.free()
	return true


## Każda linia treści mieści się w szerokości, a pierwsza strona zawsze ma co najmniej kilka linii.
func test_body_fits() -> bool:
	var width := WikiPanel.body_width(LEFT, RIGHT)
	assert_true(WikiPanel.body_rows(VIEW) >= 5, "kilka linii na stronę")
	for section in WikiText.SECTION_NAMES.size():
		for e in WikiText.entries(section, Rulers.CASTLE_RULERS):
			for line in WikiPanel.body_lines(e, LEFT, RIGHT):
				assert_true(PixelFont.text_width(line) <= width, "%s: linia w szerokości" % e.title)
	return true


## Po angielsku (#64) hasła, zakładki i treść są bez polskich liter, a zakładki mieszczą się w panelu.
func test_english_wiki() -> bool:
	Lang.load_translations()
	Lang.locale = "en"
	var polish := RegEx.create_from_string("[ąćęłńóśźżĄĆĘŁŃÓŚŹŻ]")
	var gold := RegEx.create_from_string("(?<!\\p{L})Zł(?!\\p{L})")
	for section in WikiText.SECTION_NAMES.size():
		assert_true(polish.search(Lang.t(WikiText.SECTION_NAMES[section])) == null, "zakładka %d" % section)
		for e in WikiText.entries(section, Rulers.CASTLE_RULERS):
			assert_true(polish.search(e.title) == null, "tytuł %s" % e.title)
			# „Zł” jako osobne słowo to ikona złota (PixelFont), nie polski tekst
			var text := gold.sub(_text(e), "", true)
			var m := polish.search(text)
			assert_true(m == null, "%s: %s" % [e.title, text if m == null else text.substr(maxi(0, m.get_start() - 30), 60)])
	assert_true(WikiPanel.tab_rect(0, RIGHT).position.x > LEFT, "zakładki EN w panelu")
	Lang.locale = "pl"
	return true


## Samouczek (#57): hasło z pierwszymi 10 minutami i pierwszą Wyprawą, bez epoki.
func test_tutorial_entry() -> bool:
	var e := _find(WikiText.entries(S.CLASSES), "Samouczek")
	assert_true(e != null, "hasło Samouczek")
	var text := _text(e)
	assert_true(text.contains("pierwsze 10 minut"), "pierwsze 10 minut")
	assert_true(text.contains("Drzewcarz i Toporniki"), "pierwszy łańcuch produkcji")
	assert_true(text.contains("zadanie obrony"), "obrona")
	assert_true(text.contains("Wyprawę na pierwszy zamek"), "pierwsza Wyprawa")
	assert_true(text.contains("wyłączysz w Ustawieniach"), "wyłączanie")
	assert_true(text.contains("pierwszą dobę") and text.contains("aż zamek będzie gotowy"), "ochrona nowego gracza (#1124, #1185)")
	assert_true(text.contains("dużymi zniszczeniami") and text.contains("stoi jego tarcza"), "tarcza przy portrecie (#1234)")
	assert_true(text.contains("dużo słabszych zamków"), "próg siły w doborze (#1185)")
	assert_eq(e.age, -1, "bez epoki")
	return true


## Lista jednostek wikinga (#1214): obie nazwy każdej z siedmiu, a hasła jednostek zostają przy zwykłych nazwach.
func test_viking_unit_names() -> bool:
	var own: Array[String] = [Rulers.JARL]
	var e := _find(WikiText.entries(S.CLASSES, own), "Wikingowie")
	assert_true(e != null, "hasło Wikingowie")
	for unit: int in UnitLook.VIKING_NAMES:
		assert_true(e.body.has("%s (%s)" % [UnitLook.VIKING_NAMES[unit], UnitTypes.unit_name(unit)]), "jednostka %d na liście" % unit)
		assert_true(_find(WikiText.entries(S.UNITS), UnitTypes.unit_name(unit)) != null, "hasło jednostki %d" % unit)
	return true


## Sprzedaż władcy (#1217): hasło widzi też gracz bez wikinga, a zdanie o zakupie jest tylko w czasie sprzedaży.
func test_viking_sale() -> bool:
	var none: Array[String] = []
	var jarl: Array[String] = [Rulers.JARL]
	var konung: Array[String] = [Rulers.KONUNG]
	assert_true(_find(WikiText.entries(S.CLASSES), "Wikingowie") == null, "bez sprzedaży i wikinga: bez hasła")
	var sold := _find(WikiText.entries(S.CLASSES, none, jarl), "Wikingowie")
	assert_true(sold != null and sold.body.has(WikiText.RULER_SALE_TEXT), "sprzedaż: hasło z zakupem")
	assert_true(_text(sold).contains("Jarl: ") and not _text(sold).contains("Konung: "), "perk sprzedawanego")
	var owned := _find(WikiText.entries(S.CLASSES, jarl), "Wikingowie")
	assert_true(not owned.body.has(WikiText.RULER_SALE_TEXT), "posiadacz bez sprzedaży nie czyta o zakupie")
	assert_true(_text(_find(WikiText.entries(S.CLASSES, jarl, konung), "Wikingowie")).contains("Konung: "), "posiadany i sprzedawany")
	return true


## Sprzedaż portretów (#1357): hasło o Mieszku i Janie widzi też gracz bez nich, a hasła o wikingach nie dodaje.
func test_portrait_sale() -> bool:
	var none: Array[String] = []
	var jan: Array[String] = [Rulers.JAN]
	var sold := _find(WikiText.entries(S.CLASSES, none, jan), "Mieszko I i Jan III")
	assert_true(sold != null and sold.body.has(WikiText.PORTRAIT_SALE_TEXT), "sprzedaż: hasło z zakupem")
	assert_true(_text(sold).contains("Jan III: ") and not _text(sold).contains("Mieszko I: "), "perk sprzedawanego")
	assert_true(_find(WikiText.entries(S.CLASSES, none, jan), "Wikingowie") == null, "bez hasła o wikingach")
	assert_true(not _text(WikiText.polish_entry(jan)).contains(WikiText.PORTRAIT_SALE_TEXT), "bez sprzedaży nie ma zdania o zakupie")
	return true


## Budynki wikinga (#1215): obie nazwy w haśle Wikingowie, a u gracza wikinga także w tytule hasła budynku.
func test_viking_building_names() -> bool:
	var own: Array[String] = [Rulers.JARL]
	var e := _find(WikiText.entries(S.CLASSES, own), "Wikingowie")
	assert_true(e.body.has("Długi dom (Dwór)") and e.body.has("Kamień runiczny (Kapliczka)"), "obie nazwy")
	assert_true(_find(WikiText.building_entries(), "Dwór") != null, "zwykły gracz: Dwór")
	UnitLook.own_ruler = Rulers.JARL
	assert_true(_find(WikiText.building_entries(), "Długi dom (Dwór)") != null, "wiking: Długi dom")
	UnitLook.own_ruler = ""
	return true


## Mieszko I i Jan III (#1352): hasło tylko dla posiadacza, tylko z jego władcami; samo nie dodaje hasła o wikingach.
func test_polish_rulers_only_for_owner() -> bool:
	var section: int = WikiText.Section.CLASSES
	var base := WikiText.entries(section).size()
	var entries := WikiText.entries(section, [Rulers.JAN] as Array[String])
	assert_eq(entries.size(), base + 1, "posiadacz ma jedno hasło więcej")
	assert_eq(entries[base].title, "Mieszko I i Jan III", "hasło")
	var text := "\n".join(entries[base].body)
	assert_true(text.contains("Jan III: ") and not text.contains("Mieszko I: "), "tylko posiadani")
	assert_true(text.contains("Arkebuzer (Rajtar)") and not text.contains("Woj (Topornik)"), "jednostki tylko posiadanego (#1354)")
	assert_true(not text.contains("Palatium"), "budynki Mieszka tylko dla jego właściciela (#1355)")
	assert_true(text.contains("Pałac (Dwór)"), "nazwa Dworu Jana (#1356)")
	assert_true(_text(WikiText.polish_entry([Rulers.MIESZKO])).contains("Palatium (Dwór)"), "nazwa Dworu Mieszka")
	assert_true(not _text(WikiText.polish_entry([Rulers.MIESZKO])).contains("Pałac"), "budynki Jana tylko dla jego właściciela")
	assert_eq(WikiText.entries(section, [Rulers.JARL, Rulers.JAN] as Array[String]).size(), base + 2, "z Jarlem dwa hasła")
	for e in WikiText.entries(section, [Rulers.JARL] as Array[String]):
		assert_true(not (e.title + "\n".join(e.body)).contains("Mieszko"), "%s: bez wzmianki dla innych" % e.title)
	return true


## Technologie z poziomem na epokę (ADR 0244): limit pułapek przy Dworze i Warsztacie machin, krótszy czas przy Dworze.
func test_age_leveled_techs_described() -> bool:
	var traps := Lang.t(WikiText.TRAP_TECH_TEXT) % TrapConfig.TRAPS_PER_TECH_LEVEL
	for kind: int in [K.MANOR, K.SIEGE_WORKSHOP]:
		assert_true(WikiText.building_body(kind).has(traps), "limit pułapek: %s" % BuildingTypes.NAMES[kind])
	assert_true(WikiText.building_body(K.MANOR).has(Lang.t(WikiText.WORK_TECH_TEXT) % ResearchConfig.WORK_CUT_PER_LEVEL), "czas")
	return true


## Wóz taborowy (#1377): zamiast „Tylko w ataku” ma regułę dołączania do wyprawy, bez liczb.
func test_wagon_rule() -> bool:
	var lines := WikiText.unit_body(UnitTypes.Unit.WAGON)
	assert_true(lines.has(WikiText.ATTACHED_TEXT), "reguła wozu")
	assert_true(not lines.has("Tylko w ataku: nie broni zamku."), "bez ogólnej linii")
	assert_true(WikiText.unit_body(UnitTypes.Unit.RAM).has("Tylko w ataku: nie broni zamku."), "Taran bez zmian")
	return true


## Władcy testerów (#1390): hasło tylko dla posiadacza i tylko z jego perkami.
func test_tester_rulers_only_for_owner() -> bool:
	assert_true(_find(WikiText.entries(S.CLASSES), "Władcy testerów") == null, "bez nich nie ma hasła")
	var e := _find(WikiText.entries(S.CLASSES, [Rulers.ALCHEMIK] as Array[String]), "Władcy testerów")
	assert_true(e != null and _text(e).contains("Alchemik: ") and not _text(e).contains("Zegarmistrz: "), "tylko posiadani")
	return true


## Władcy pustyni (#1406): hasło tylko dla posiadacza i tylko z jego perkami.
func test_desert_rulers_only_for_owner() -> bool:
	assert_true(_find(WikiText.entries(S.CLASSES), "Władcy pustyni") == null, "bez nich nie ma hasła")
	var e := _find(WikiText.entries(S.CLASSES, [Rulers.SALADYN] as Array[String]), "Władcy pustyni")
	assert_true(e != null and _text(e).contains("Saladyn: ") and not _text(e).contains("Al-Mansur: "), "tylko posiadani")
	assert_true(_text(e).contains("To tylko wygląd"), "pustynia")
	for kind: int in BuildingLook.DESERT_NAMES:
		assert_true(e.body.has(BuildingLook.both_names(kind, Rulers.SALADYN)), "budynek %d" % kind)
	for unit: int in UnitLook.SALADYN_NAMES:
		assert_true(e.body.has(UnitLook.both_names(unit, Rulers.SALADYN)), "jednostka %d Saladyna" % unit)
	for unit: int in UnitLook.MANSUR_NAMES:
		assert_true(not e.body.has(UnitLook.both_names(unit, Rulers.MANSUR)), "bez jednostek Al-Mansura")
	var mansur := _find(WikiText.entries(S.CLASSES, [Rulers.MANSUR] as Array[String]), "Władcy pustyni")
	for unit: int in UnitLook.MANSUR_NAMES:
		assert_true(mansur.body.has(UnitLook.both_names(unit, Rulers.MANSUR)), "jednostka %d Al-Mansura" % unit)
	for unit: int in UnitLook.SALADYN_NAMES:
		assert_true(not mansur.body.has(UnitLook.both_names(unit, Rulers.SALADYN)), "bez jednostek Saladyna")
	return true


## Krzyżowcy (#1428): hasło tylko dla posiadacza i tylko z jego perkami.
func test_crusaders_only_for_owner() -> bool:
	assert_true(_find(WikiText.entries(S.CLASSES), "Krzyżowcy") == null, "bez nich nie ma hasła")
	var e := _find(WikiText.entries(S.CLASSES, [Rulers.MOLAY] as Array[String]), "Krzyżowcy")
	assert_true(e != null and _text(e).contains("pustyni"), "teren zamku")
	assert_true(e != null and _text(e).contains("de Molay: ") and not _text(e).contains("von Jungingen: "), "tylko posiadani")
	assert_true(_text(e).contains("w siodle") and not _text(e).contains("Mocniejsze mury"), "zasady perka tylko posiadanego")
	assert_true(e.body.has("Komandoria (Dwór)"), "nazwa Dworu")
	assert_true(_text(e).contains("chorągwie") and _text(e).contains("buławy"), "dekoracje")
	var other := _text(_find(WikiText.entries(S.CLASSES, [Rulers.JUNGINGEN] as Array[String]), "Krzyżowcy"))
	assert_true(other.contains("von Jungingen: ") and not other.contains("de Molay: "), "sam von Jungingen")
	assert_true(other.contains("Mocniejsze mury") and not other.contains("w siodle"), "zasady perka von Jungingena")
	for owner in Rulers.CRUSADERS:
		var entry := _find(WikiText.entries(S.CLASSES, [owner] as Array[String]), "Krzyżowcy")
		for id in Rulers.CRUSADERS:
			assert_eq(UnitLook.names_of(id).size(), 4, "%s: cztery jednostki" % id)
			for unit: int in UnitLook.names_of(id):
				assert_eq(entry.body.has(UnitLook.both_names(unit, id)), id == owner, "%s w haśle dla %s: jednostka %d" % [id, owner, unit])
	return true


## Władcy Japonii (#1452): hasło tylko dla posiadacza, tylko z jego perkiem i jednostkami.
func test_japan_only_for_owner() -> bool:
	assert_true(_find(WikiText.entries(S.CLASSES), "Władcy Japonii") == null, "bez nich nie ma hasła")
	for owner in Rulers.JAPAN:
		var e := _find(WikiText.entries(S.CLASSES, [owner] as Array[String]), "Władcy Japonii")
		assert_true(e != null and _text(e).contains("wiśniami"), "teren zamku")
		assert_true(e.body.has("Goten (Dwór)"), "nazwa Dworu")
		assert_true(_text(e).contains("wachlarze") and _text(e).contains("katany"), "dekoracje")
		assert_eq(_text(e).contains("Premię Nobunagi"), owner == Rulers.NOBUNAGA, "%s: zasady perka Nobunagi" % owner)
		assert_eq(_text(e).contains("osłabia morale załogi"), owner == Rulers.IEYASU, "%s: zasady perka Ieyasu" % owner)
		for id in Rulers.JAPAN:
			assert_eq(_text(e).contains("%s: " % Rulers.ruler_name(id)), id == owner, "%s w haśle dla %s" % [id, owner])
			assert_eq(UnitLook.names_of(id).size(), 4, "%s: cztery jednostki" % id)
			for unit: int in UnitLook.names_of(id):
				assert_eq(e.body.has(UnitLook.both_names(unit, id)), id == owner, "%s w haśle dla %s: jednostka %d" % [id, owner, unit])
	return true


## Szturm epok V i VI (ADR 0248): zdanie o burzeniu mają tylko jednostki z premią, a Prochownia zdanie o działach.
func test_modern_siege_lines() -> bool:
	var line := Lang.t(WikiText.MODERN_SIEGE_TEXT)
	var guns := Lang.t(WikiText.MODERN_ARTILLERY_TEXT)
	assert_true(WikiText.unit_body(U.FUSILIER).has(line), "Fizylier")
	assert_true(WikiText.unit_body(U.MORTAR).has(guns), "Moździerz")
	for unit: int in [U.CULVERIN, U.PETARDIER, U.POWDER_MINER, U.AXE_WARRIOR]:
		assert_true(not WikiText.unit_body(unit).has(line) and not WikiText.unit_body(unit).has(guns), UnitTypes.unit_name(unit))
	assert_true(WikiText.building_body(K.POWDER_HOUSE).has(Lang.t(WikiText.MODERN_GUNS_TEXT)), "Prochownia")
	return true
