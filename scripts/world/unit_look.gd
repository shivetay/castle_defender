class_name UnitLook
extends RefCounted
## Nazwy jednostek według władcy (#1214, ADR 0192): siedem jednostek ma u wikinga (Jarl i Konung tak samo) własną nazwę,
## a ikonę w PixelIcons.VIKING_UNITS. Statystyki, koszty i wymagania się nie zmieniają, więc symulacja o tym nie wie.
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

## Władca zamku gracza na ekranach gry (jak PixelUi.theme_age); ustawia go main przy zmianie władcy.
static var own_ruler := ""


## Czy `unit` ma u władcy `ruler` własną nazwę i ikonę.
static func is_restyled(unit: int, ruler: String) -> bool:
	return Rulers.is_viking(ruler) and VIKING_NAMES.has(unit)


## Nazwa jednostki w wojsku gracza.
static func own_name(unit: int) -> String:
	return Lang.t(VIKING_NAMES[unit]) if is_restyled(unit, own_ruler) else UnitTypes.unit_name(unit)


## Krótka nazwa jednostki w wojsku gracza, na kafelki i do komunikatów.
static func own_short(unit: int) -> String:
	return Lang.t(VIKING_NAMES[unit]) if is_restyled(unit, own_ruler) else Lang.short(UnitTypes.SHORT_NAMES[unit])


## Nazwa na kartę jednostki gracza: u wikinga obie, np. „Huskarl (Drużynnik)”.
static func own_full_name(unit: int) -> String:
	return both_names(unit) if is_restyled(unit, own_ruler) else UnitTypes.unit_name(unit)


## Nazwa wikińska ze zwykłą w nawiasie; `unit` musi być w VIKING_NAMES.
static func both_names(unit: int) -> String:
	return "%s (%s)" % [Lang.t(VIKING_NAMES[unit]), UnitTypes.unit_name(unit)]
