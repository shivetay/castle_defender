class_name LegacyUnits
extends RefCounted
## Odblokowane jednostki dziedzictwa gracza (#817, ADR 0095, ADR 0113): jednostka (UnitTypes.LEGACY) → najlepsza
## liga wariantu (0 Drewniana..5 Cesarska, proporzec według ligi). Odblokowanie zapisuje serwer przy rozliczeniu
## sezonu (`public.player_rewards`, rodzaj `legacy_unit`); gra tylko je czyta i nie trzyma w zapisie. Bez
## odblokowania Recruitment nie szkoli jednostki dziedzictwa (Result.NOT_UNLOCKED).

## Jednostka → najwyższa liga z wierszy odblokowania.
var unlocked: Dictionary[int, int] = {}


## Dopisuje odblokowanie jednostki `unit` w wariancie ligi `league`; zostaje najlepszy wariant. Jednostka spoza
## UnitTypes.LEGACY i liga ujemna nic nie zmieniają.
func unlock(unit: int, league: int) -> void:
	if not UnitTypes.is_legacy(unit) or league < 0:
		return
	unlocked[unit] = maxi(league, int(unlocked.get(unit, -1)))


## Czy jednostka `unit` jest odblokowana.
func has(unit: int) -> bool:
	return unlocked.has(unit)


## Najlepsza liga wariantu jednostki `unit` albo -1 bez odblokowania.
func league(unit: int) -> int:
	return int(unlocked.get(unit, -1))


## Najlepsza liga spośród odblokowanych jednostek albo -1 bez odblokowania: kolor proporca Kwatery weteranów na
## Donżonie (BuildingArt.draw_veteran_banner).
func best_league() -> int:
	var best := -1
	for l: int in unlocked.values():
		best = maxi(best, l)
	return best


## Pierwsza odblokowana jednostka w kolejności UnitTypes.LEGACY albo -1: ją zaznacza Kwatera weteranów (#817).
func first_unit() -> int:
	for unit in UnitTypes.LEGACY:
		if has(unit):
			return unit
	return -1
