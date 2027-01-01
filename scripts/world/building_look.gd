class_name BuildingLook
extends RefCounted
## Nazwy budynków według władcy gracza (#1215, ADR 0192): u wikinga Dwór to w każdej epoce „Długi dom”, a Kapliczka
## epoki I „Kamień runiczny”; u Mieszka I Dwór to „Palatium” (#1355, ADR 0238), a u Jana III „Pałac” (#1356). U Saladyna i Al-Mansura
## (#1410, ADR 0250) Dwór to „Kasba”, a Kapliczka i Kaplica „Dom mądrości”. U de Molaya i von Jungingena (#1432, ADR 0252)
## Dwór to „Komandoria”, a u Nobunagi i Ieyasu (#1456, ADR 0254) „Goten”. Reszta budynków, warunki
## („wymaga Dworu 5”), zadania i cudze zamki zostają przy nazwach z BuildingTypes. Władcę bierze z UnitLook.own_ruler, a wygląd rysują VikingBuildingArt,
## DesertBuildingArt, CrusaderBuildingArt i JapanBuildingArt.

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
const DESERT_NAMES: Dictionary[int, String] = {
	BuildingTypes.Kind.MANOR: "Kasba",
	BuildingTypes.Kind.CHAPEL: "Dom mądrości",
}
const CRUSADER_NAMES: Dictionary[int, String] = {
	BuildingTypes.Kind.MANOR: "Komandoria",
}
const JAPAN_NAMES: Dictionary[int, String] = {
	BuildingTypes.Kind.MANOR: "Goten",
}
## Władca → jego nazwy budynków; kto nie ma tu wpisu, ma zwykłe.
const RULER_NAMES: Dictionary[String, Dictionary] = {
	Rulers.JARL: VIKING_NAMES,
	Rulers.KONUNG: VIKING_NAMES,
	Rulers.MIESZKO: MIESZKO_NAMES,
	Rulers.JAN: JAN_NAMES,
	Rulers.SALADYN: DESERT_NAMES,
	Rulers.MANSUR: DESERT_NAMES,
	Rulers.MOLAY: CRUSADER_NAMES,
	Rulers.JUNGINGEN: CRUSADER_NAMES,
	Rulers.NOBUNAGA: JAPAN_NAMES,
	Rulers.IEYASU: JAPAN_NAMES,
}
## Własna nazwa → skrót, gdy nie mieści się na kafelku budowy.
const SHORT_NAMES: Dictionary[String, String] = {
	"Kamień runiczny": "Runy",
	"Dom mądrości": "Mądrość",
}


## Nazwy budynków władcy `ruler`, puste przy zwykłych.
static func names_of(ruler: String) -> Dictionary[int, String]:
	return RULER_NAMES.get(ruler, {} as Dictionary[int, String])


## Czy budynek gracza ma nazwę swojego władcy; Kaplica od epoki II zostaje Kaplicą, a u władców
## pustyni Domem mądrości.
static func is_renamed(kind: int, level: int = 0) -> bool:
	return names_of(UnitLook.own_ruler).has(kind) \
			and (kind != BuildingTypes.Kind.CHAPEL or Ages.of_level(level) == 0 or Rulers.is_desert(UnitLook.own_ruler))


## Nazwa budynku w zamku gracza; parametry jak w BuildingTypes.name_of.
static func own_name(kind: int, research: Research = null, level: int = 0) -> String:
	return Lang.t(names_of(UnitLook.own_ruler)[kind]) if is_renamed(kind, level) else BuildingTypes.name_of(kind, research, level)


## Krótka nazwa budynku w zamku gracza, na kafelki i do kolejki.
static func own_short(kind: int, level: int = 0) -> String:
	if not is_renamed(kind, level):
		return BuildingTypes.short_name_of(kind, level)
	var own := names_of(UnitLook.own_ruler)[kind]
	return Lang.t(SHORT_NAMES.get(own, own) as String)


## Nazwa na kartę budynku gracza i do Wiki: obie, gdy władca ma własną, np. „Długi dom (Dwór)”.
static func own_full_name(kind: int, research: Research = null, level: int = 0) -> String:
	return both_names(kind, UnitLook.own_ruler, level) if is_renamed(kind, level) else BuildingTypes.name_of(kind, research, level)


## Nazwa u władcy `ruler` ze zwykłą w nawiasie, np. „Dom mądrości (Kaplica)” od epoki II; `kind` musi być w names_of(ruler).
static func both_names(kind: int, ruler: String, level: int = 0) -> String:
	var late := kind == BuildingTypes.Kind.CHAPEL and Ages.of_level(level) >= 1
	var plain := BuildingTypes.CHAPEL_AGE_II_NAME if late else BuildingTypes.NAMES[kind]
	return "%s (%s)" % [Lang.t(names_of(ruler)[kind]), Lang.t(plain)]
