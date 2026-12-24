class_name BuildingLook
extends RefCounted
## Nazwy budynków według władcy gracza (#1215, ADR 0192): u wikinga Dwór to w każdej epoce „Długi dom”, a Kapliczka
## epoki I „Kamień runiczny”; u Mieszka I Dwór to „Palatium” (#1355, ADR 0238), a u Jana III „Pałac” (#1356). Reszta budynków, warunki
## („wymaga Dworu 5”), zadania i cudze zamki zostają przy nazwach z BuildingTypes. Władcę bierze z UnitLook.own_ruler, a wygląd rysuje VikingBuildingArt.

## Rodzaj → nazwa u wikinga (Jarl i Konung tak samo).
const VIKING_NAMES: Dictionary[int, String] = {
	BuildingTypes.Kind.MANOR: "Długi dom",
	BuildingTypes.Kind.CHAPEL: "Kamień runiczny",
}
const MIESZKO_NAMES: Dictionary[int, String] = {
	BuildingTypes.Kind.MANOR: "Palatium",
}
const JAN_NAMES: Dictionary[int, String] = {
	BuildingTypes.Kind.MANOR: "Pałac",
}
## Władca → jego nazwy budynków; kto nie ma tu wpisu, ma zwykłe.
const RULER_NAMES: Dictionary[String, Dictionary] = {
	Rulers.JARL: VIKING_NAMES,
	Rulers.KONUNG: VIKING_NAMES,
	Rulers.MIESZKO: MIESZKO_NAMES,
	Rulers.JAN: JAN_NAMES,
}
## Skróty nazw, które nie mieszczą się na kafelku budowy.
const VIKING_SHORT_NAMES: Dictionary[int, String] = {
	BuildingTypes.Kind.CHAPEL: "Runy",
}


## Nazwy budynków władcy `ruler`, puste przy zwykłych.
static func names_of(ruler: String) -> Dictionary[int, String]:
	return RULER_NAMES.get(ruler, {} as Dictionary[int, String])


## Czy budynek gracza ma nazwę swojego władcy; Kaplica od epoki II zostaje Kaplicą.
static func is_renamed(kind: int, level: int = 0) -> bool:
	return names_of(UnitLook.own_ruler).has(kind) \
			and (kind != BuildingTypes.Kind.CHAPEL or Ages.of_level(level) == 0)


## Nazwa budynku w zamku gracza; parametry jak w BuildingTypes.name_of.
static func own_name(kind: int, research: Research = null, level: int = 0) -> String:
	return Lang.t(names_of(UnitLook.own_ruler)[kind]) if is_renamed(kind, level) else BuildingTypes.name_of(kind, research, level)


## Krótka nazwa budynku w zamku gracza, na kafelki i do kolejki.
static func own_short(kind: int, level: int = 0) -> String:
	if not is_renamed(kind, level):
		return BuildingTypes.short_name_of(kind, level)
	return Lang.t(VIKING_SHORT_NAMES.get(kind, names_of(UnitLook.own_ruler)[kind]) as String)


## Nazwa na kartę budynku gracza i do Wiki: obie, gdy władca ma własną, np. „Długi dom (Dwór)”.
static func own_full_name(kind: int, research: Research = null, level: int = 0) -> String:
	return both_names(kind, UnitLook.own_ruler) if is_renamed(kind, level) else BuildingTypes.name_of(kind, research, level)


## Nazwa u władcy `ruler` ze zwykłą w nawiasie; `kind` musi być w names_of(ruler).
static func both_names(kind: int, ruler: String) -> String:
	return "%s (%s)" % [Lang.t(names_of(ruler)[kind]), Lang.t(BuildingTypes.NAMES[kind])]
