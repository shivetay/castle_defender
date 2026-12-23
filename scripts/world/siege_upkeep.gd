class_name SiegeUpkeep
extends RefCounted
## Utrzymanie machin oblężniczych w złocie (#535, ADR 0045, ADR 0146). Złoto odejmuje serwer przy zapisie zamku
## (`private.castle_siege_upkeep`): pełne doby od ostatniego naliczenia, najwyżej MAX_DAYS naraz, według machin
## z oddziałów (także w garnizonie). Odjęte złoto przychodzi w `loot_applied`, a kwota z zapisu w
## `castles.siege_upkeep_charged`. Machiny nieopłacone w ostatniej dobie (`castles.siege_unpaid`) nie idą do ataku,
## ale bronią. Telefon niczego sam nie odlicza: pokazuje koszt na dobę i blokuje nieopłacone machiny w składzie
## wyprawy. Stawki są te same co w `private.siege_upkeep_rate` (najnowsza wersja w migracji `*_age_five_artillery.sql`).

## Złoto na dobę za jedną małą machinę: Taran, Kot, Balista, Perriera, Wóz bojowy, Rakiety.
const SMALL_GOLD := 1
## Złoto na dobę za jedną dużą machinę: Mangonela, Trebusz, Wieża oblężnicza, Taraśnica, Kolubryna, Bombarda,
## Działo 12-funtowe, Haubica, Artyleria konna, Moździerz, Kartauna.
const BIG_GOLD := 3
const SMALL: Array[int] = [UnitTypes.Unit.RAM, UnitTypes.Unit.MANTLET, UnitTypes.Unit.BALLISTA,
		UnitTypes.Unit.PERRIER, UnitTypes.Unit.WAR_WAGON, UnitTypes.Unit.ROCKETS]
const BIG: Array[int] = [UnitTypes.Unit.MANGONEL, UnitTypes.Unit.TREBUCHET, UnitTypes.Unit.SIEGE_TOWER,
		UnitTypes.Unit.FIELD_GUN, UnitTypes.Unit.CULVERIN, UnitTypes.Unit.BOMBARD,
		UnitTypes.Unit.TWELVE_POUNDER, UnitTypes.Unit.HOWITZER, UnitTypes.Unit.HORSE_ARTILLERY,
		UnitTypes.Unit.MORTAR, UnitTypes.Unit.CANNON_ROYAL]
## Najwięcej dób w jednym naliczeniu (TYMCZASOWE); starsze przepadają bez opłaty.
const MAX_DAYS := 7


## Złoto na dobę za jedną jednostkę `unit`; 0 dla jednostek, które nie płacą (ludzie-inżynierowie też).
static func rate(unit: int) -> int:
	if SMALL.has(unit):
		return SMALL_GOLD
	if BIG.has(unit):
		return BIG_GOLD
	return 0


## Złoto na dobę za wszystkie wyszkolone machiny w oddziałach `recruitment` (także w garnizonie).
static func daily_gold(recruitment: Recruitment) -> int:
	var sum := 0
	for s in recruitment.squads:
		sum += s.count * rate(s.unit)
	return sum


## Nieopłacone machiny, które zamek jeszcze ma, {numer: sztuki} (serwer liczy tak samo w `private.siege_unpaid_cost`).
static func unpaid_owned(recruitment: Recruitment) -> Dictionary:
	var out: Dictionary = {}
	for unit: int in recruitment.siege_unpaid:
		var n := mini(int(recruitment.siege_unpaid[unit]), recruitment.army_of(unit))
		if n > 0:
			out[unit] = n
	return out


## Ile sztuk stoi bez opłaty.
static func unpaid_count(recruitment: Recruitment) -> int:
	var sum := 0
	for n: int in unpaid_owned(recruitment).values():
		sum += n
	return sum


## Koszt przycisku Opłać (#1327, ADR 0227): jedna doba za nieopłacone sztuki. Złoto i tak odejmuje serwer.
static func unpaid_cost(recruitment: Recruitment) -> int:
	var owned := unpaid_owned(recruitment)
	var sum := 0
	for unit: int in owned:
		sum += int(owned[unit]) * rate(unit)
	return sum


## Nieopłacone machiny z odpowiedzi serwera ({"numer": sztuki}) jako {numer: sztuki}; złe wpisy odpadają.
static func parse_unpaid(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not raw is Dictionary:
		return out
	for key: Variant in raw as Dictionary:
		var v: Variant = (raw as Dictionary)[key]
		if not (key is String and (key as String).is_valid_int()) or not (v is int or v is float):
			continue
		var unit := int(key)
		if rate(unit) > 0 and int(v) > 0:
			out[unit] = int(v)
	return out
