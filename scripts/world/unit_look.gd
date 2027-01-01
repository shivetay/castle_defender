class_name UnitLook
extends RefCounted
## Nazwy jednostek według władcy: siedem jednostek ma własną nazwę u wikinga (#1214, ADR 0192, Jarl i Konung tak samo),
## a po cztery u Mieszka I i Jana III (#1354, ADR 0238), Saladyna i Al-Mansura (#1409, ADR 0250) oraz de Molaya
## i von Jungingena (#1431, ADR 0252), a także Nobunagi i Ieyasu (#1455, ADR 0254). Ikony są w PixelIcons.RULER_UNITS. Statystyki, koszty i wymagania się nie zmieniają, więc symulacja o tym nie wie.
## Boty, fale Oblężenia i dziedzictwo w Skarbcu zostają przy UnitTypes.unit_name.

## Jednostka → nazwa u wikinga. Każda mieści się na kafelku, więc nie ma osobnych skrótów.
const VIKING_NAMES: Dictionary[int, String] = {
	UnitTypes.Unit.PEASANT: "Karl",
	UnitTypes.Unit.AXE_WARRIOR: "Berserk",
	UnitTypes.Unit.JAVELINEER: "Dreng",
	UnitTypes.Unit.SHIELDBEARER: "Hirdman",
	UnitTypes.Unit.SPEARMAN: "Wiking",
	UnitTypes.Unit.GAMBESON_WARRIOR: "Huskarl",
	UnitTypes.Unit.HALBERDIER: "Wareg",
}
## Jednostka → nazwa u Mieszka I i u Jana III; też mieszczą się na kafelku.
const MIESZKO_NAMES: Dictionary[int, String] = {
	UnitTypes.Unit.AXE_WARRIOR: "Woj",
	UnitTypes.Unit.RIDER: "Konny woj",
	UnitTypes.Unit.GAMBESON_WARRIOR: "Pancerny",
	UnitTypes.Unit.LANCER: "Witeź",
}
const JAN_NAMES: Dictionary[int, String] = {
	UnitTypes.Unit.MERCENARY: "Wybraniec",
	UnitTypes.Unit.MUSKETEER: "Janczar",
	UnitTypes.Unit.GUARDSMAN: "Drabant",
	UnitTypes.Unit.REITER: "Arkebuzer",
}
## Jednostka → nazwa u Saladyna i u Al-Mansura; źródła nazw są w ADR 0250 i w opisie PR #1416.
const SALADYN_NAMES: Dictionary[int, String] = {
	UnitTypes.Unit.RIDER: "Beduin",
	UnitTypes.Unit.GAMBESON_WARRIOR: "Mameluk",
	UnitTypes.Unit.REFLEX_ARCHER: "Nabbal",
	UnitTypes.Unit.LANCER: "Faris",
}
const MANSUR_NAMES: Dictionary[int, String] = {
	UnitTypes.Unit.ARQUEBUSIER: "Andaluz",
	UnitTypes.Unit.MOUNTED_CROSSBOWMAN: "Spahis",
	UnitTypes.Unit.MUSKETEER: "Arma",
	UnitTypes.Unit.GUARDSMAN: "Mechazni",
}
## Jednostka → nazwa u de Molaya i u von Jungingena; źródła nazw są w opisie PR-a do #1431.
const MOLAY_NAMES: Dictionary[int, String] = {
	UnitTypes.Unit.AXE_WARRIOR: "Giermek",
	UnitTypes.Unit.RIDER: "Turkopol",
	UnitTypes.Unit.GAMBESON_WARRIOR: "Serwient",
	UnitTypes.Unit.LANCER: "Brat rycerz",
}
const JUNGINGEN_NAMES: Dictionary[int, String] = {
	UnitTypes.Unit.AXE_WARRIOR: "Knecht",
	UnitTypes.Unit.GAMBESON_WARRIOR: "Półbrat",
	UnitTypes.Unit.KNIGHT: "Rycerz zakonny",
	UnitTypes.Unit.MERCENARY: "Zaciężny",
}
## Jednostka → nazwa u Nobunagi i u Ieyasu; źródła nazw są w komentarzu do #1455. Ashigaru i Teppo mają obaj.
const NOBUNAGA_NAMES: Dictionary[int, String] = {
	UnitTypes.Unit.SPEARMAN: "Ashigaru",
	UnitTypes.Unit.GAMBESON_WARRIOR: "Samuraj",
	UnitTypes.Unit.LANCER: "Konny samuraj",
	UnitTypes.Unit.ARQUEBUSIER: "Teppo",
}
const IEYASU_NAMES: Dictionary[int, String] = {
	UnitTypes.Unit.MERCENARY: "Ashigaru",
	UnitTypes.Unit.PIKEMAN: "Nagae-yari",
	UnitTypes.Unit.GUARDSMAN: "Hatamoto",
	UnitTypes.Unit.MUSKETEER: "Teppo",
}
## Władca → jego nazwy jednostek; kogo tu nie ma, ten ma zwykłe.
const RULER_NAMES: Dictionary[String, Dictionary] = {
	Rulers.JARL: VIKING_NAMES,
	Rulers.KONUNG: VIKING_NAMES,
	Rulers.MIESZKO: MIESZKO_NAMES,
	Rulers.JAN: JAN_NAMES,
	Rulers.SALADYN: SALADYN_NAMES,
	Rulers.MANSUR: MANSUR_NAMES,
	Rulers.MOLAY: MOLAY_NAMES,
	Rulers.JUNGINGEN: JUNGINGEN_NAMES,
	Rulers.NOBUNAGA: NOBUNAGA_NAMES,
	Rulers.IEYASU: IEYASU_NAMES,
}

## Władca zamku gracza na ekranach gry (jak PixelUi.theme_age); ustawia go main przy zmianie władcy.
static var own_ruler := ""


## Jednostki z własną nazwą u władcy `ruler` (jednostka → nazwa); puste, gdy ma zwykłe.
static func names_of(ruler: String) -> Dictionary:
	return RULER_NAMES.get(ruler, {}) as Dictionary


## Czy `unit` ma u władcy `ruler` własną nazwę i ikonę.
static func is_restyled(unit: int, ruler: String) -> bool:
	return names_of(ruler).has(unit)


## Własna nazwa jednostki u władcy `ruler`; `unit` musi być w names_of(ruler).
static func styled_name(unit: int, ruler: String) -> String:
	return Lang.t(names_of(ruler)[unit] as String)


## Nazwa jednostki w wojsku gracza.
static func own_name(unit: int) -> String:
	return styled_name(unit, own_ruler) if is_restyled(unit, own_ruler) else UnitTypes.unit_name(unit)


## Krótka nazwa jednostki w wojsku gracza, na kafelki i do komunikatów.
static func own_short(unit: int) -> String:
	return styled_name(unit, own_ruler) if is_restyled(unit, own_ruler) else Lang.short(UnitTypes.SHORT_NAMES[unit])


## Nazwa na kartę jednostki gracza: u władcy ze stylem obie, np. „Huskarl (Drużynnik)”.
static func own_full_name(unit: int) -> String:
	return both_names(unit, own_ruler) if is_restyled(unit, own_ruler) else UnitTypes.unit_name(unit)


## Nazwa u władcy `ruler` ze zwykłą w nawiasie; `unit` musi być w names_of(ruler).
static func both_names(unit: int, ruler: String) -> String:
	return "%s (%s)" % [styled_name(unit, ruler), UnitTypes.unit_name(unit)]
