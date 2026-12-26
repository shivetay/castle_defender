class_name ArmySupply
extends RefCounted
## Zaopatrzenie armii (#1376, ADR 0243): raz na dobę wojsko zużywa nadwyżki towarów ze zbrojowni. Towary odejmuje serwer
## przy zapisie zamku (`private.castle_supply`, migracja `*_army_supply.sql`), a telefon stosuje jego odpowiedź
## (`castles.supply_applied`, `castles.supply_left_ms`) i sam niczego nie nalicza. Brak nadwyżek niczego nie blokuje.
## Zaopatrzona armia szkoli się szybciej przez następną dobę. Przełącznik to Goods.supply. Liczby TYMCZASOWE, takie same
## jak na serwerze; pilnuje tego `tests/test_army_supply.gd`.

## Tyle sztuk każdego towaru zawsze zostaje w zbrojowni.
const RESERVE := 300
## Zapotrzebowanie na dobę: tyle procent kosztu szkolenia armii w towarach.
const DEMAND_PERCENT := 50
## Czas szkolenia zaopatrzonej armii w procentach.
const TRAIN_PERCENT := 90
## Od której epoki zamku (0 = I) armia zużywa towary.
const FIRST_AGE := 1
const DAY_MS := 24 * 3600 * 1000
## Towary, których armia nie zużywa: koń to nie sprzęt do naprawy.
const EXCLUDED: Array[int] = [GoodsConfig.Good.HORSE]


## Czy jednostka `unit` zużywa towary: machiny płacą utrzymanie w złocie (SiegeUpkeep).
static func uses(unit: int) -> bool:
	return SiegeUpkeep.rate(unit) == 0


## Zapotrzebowanie wyszkolonej armii (także garnizonu) na dobę w zamku epoki `age`: {towar: sztuki > 0}. Suma całej armii,
## zaokrąglona w dół; w epoce I puste.
static func demand(recruitment: Recruitment, age: int) -> Dictionary:
	var out: Dictionary = {}
	if age < FIRST_AGE:
		return out
	var sums: Dictionary = {}
	for s in recruitment.squads:
		if s.count <= 0 or not uses(s.unit):
			continue
		var cost := UnitTypes.goods_cost(s.unit, age)
		for good: int in cost:
			if not EXCLUDED.has(good):
				sums[good] = int(sums.get(good, 0)) + s.count * int(cost[good])
	for good: int in sums:
		@warning_ignore("integer_division")
		var n := int(sums[good]) * DEMAND_PERCENT / 100
		if n > 0:
			out[good] = n
	return out


## Czy premia do szkolenia trwa w chwili `now_ms`; wyłączony przełącznik ją wstrzymuje.
static func active(goods: Goods, recruitment: Recruitment, now_ms: int) -> bool:
	return goods != null and goods.supply and now_ms < recruitment.supplied_until_ms


## Czas szkolenia `duration_ms` z premią, w dół do pełnych ms.
static func train_ms(duration_ms: int, supplied: bool) -> int:
	@warning_ignore("integer_division")
	return duration_ms * TRAIN_PERCENT / 100 if supplied else duration_ms
