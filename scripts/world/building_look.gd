class_name BuildingLook
extends RefCounted
## Nazwy budynków według władcy gracza (#1215, ADR 0192): u wikinga Dwór to w każdej epoce „Długi dom”, a Kapliczka
## epoki I „Kamień runiczny”. Reszta budynków, warunki („wymaga Dworu 5”), zadania i cudze zamki zostają przy nazwach
## z BuildingTypes. Władcę bierze z UnitLook.own_ruler, a wygląd rysuje VikingBuildingArt.

## Rodzaj → nazwa u wikinga (Jarl i Konung tak samo).
const VIKING_NAMES: Dictionary[int, String] = {
	BuildingTypes.Kind.MANOR: "Długi dom",
	BuildingTypes.Kind.CHAPEL: "Kamień runiczny",
}
## Skróty nazw, które nie mieszczą się na kafelku budowy.
const VIKING_SHORT_NAMES: Dictionary[int, String] = {
	BuildingTypes.Kind.CHAPEL: "Runy",
}


## Czy budynek gracza ma wikińską nazwę; Kaplica od epoki II zostaje Kaplicą.
static func is_renamed(kind: int, level: int = 0) -> bool:
	return Rulers.is_viking(UnitLook.own_ruler) and VIKING_NAMES.has(kind) \
			and (kind != BuildingTypes.Kind.CHAPEL or Ages.of_level(level) == 0)


## Nazwa budynku w zamku gracza; parametry jak w BuildingTypes.name_of.
static func own_name(kind: int, research: Research = null, level: int = 0) -> String:
	return Lang.t(VIKING_NAMES[kind]) if is_renamed(kind, level) else BuildingTypes.name_of(kind, research, level)


## Krótka nazwa budynku w zamku gracza, na kafelki i do kolejki.
static func own_short(kind: int, level: int = 0) -> String:
	if not is_renamed(kind, level):
		return BuildingTypes.short_name_of(kind, level)
	return Lang.t(VIKING_SHORT_NAMES.get(kind, VIKING_NAMES[kind]) as String)


## Nazwa na kartę budynku gracza i do Wiki: u wikinga obie, np. „Długi dom (Dwór)”.
static func own_full_name(kind: int, research: Research = null, level: int = 0) -> String:
	return both_names(kind) if is_renamed(kind, level) else BuildingTypes.name_of(kind, research, level)


## Nazwa wikińska ze zwykłą w nawiasie; `kind` musi być w VIKING_NAMES.
static func both_names(kind: int) -> String:
	return "%s (%s)" % [Lang.t(VIKING_NAMES[kind]), Lang.t(BuildingTypes.NAMES[kind])]
