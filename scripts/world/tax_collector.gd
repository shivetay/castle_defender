class_name TaxCollector
extends RefCounted
## Poborca podatkowy (#372, ADR 0090): stałe źródło złota. Za każdą pełną dobę od ukończenia budynku do skrzyni
## wpada `rate(epoka zamku)` złota, najwyżej za CAP_DAYS dób. Doby liczy i złoto wypłaca serwer
## (`public.tax_status`, `public.claim_tax`, migracja `*_tax_collector.sql`) swoim zegarem; telefon pokazuje stan
## skrzyni z serwera (Status) i dopisuje złoto dopiero z odpowiedzi serwera (`loot_applied`). Liczby TYMCZASOWE.
## Ten sam rachunek jest tu (pending), żeby testy pilnowały zgodności z funkcją serwera.

## Ile dób mieści skrzynia (TAX_CAP_DAYS w migracji).
const CAP_DAYS := 7
## Doba w ms (pełne doby od zegara Poborcy).
const DAY_MS := 24 * 3600 * 1000


## Złoto za dobę w epoce zamku `age` (0 = epoka I): 1 zł × numer epoki (I: 1 … IV: 4, docelowo VI: 6).
static func rate(age: int) -> int:
	return maxi(age, 0) + 1


## Czy zamek ma gotowego Poborcę (poziom 1, nie plac budowy). Ruina też się liczy, jak na serwerze.
static func has_collector(grid: BuildGrid) -> bool:
	for id: int in grid.kinds:
		if grid.kinds[id] == BuildingTypes.Kind.TAX_COLLECTOR and grid.levels.get(id, 0) >= 1:
			return true
	return false


## Złoto w skrzyni jak `private.tax_pending` na serwerze: doby zamknięte wcześniej (`banked_days`, `banked_gold`,
## po stawkach dawnych epok) i pełne doby bieżącego okresu od `since_ms` po stawce epoki `age`, razem najwyżej
## CAP_DAYS dób. `since_ms` < 0: zegar stoi (brak Poborcy). Zwraca [złoto, doby].
static func pending(banked_gold: int, banked_days: int, since_ms: int, age: int, now_ms: int) -> Array[int]:
	var days := clampi(banked_days, 0, CAP_DAYS)
	var gold := maxi(banked_gold, 0)
	if since_ms >= 0 and now_ms > since_ms:
		@warning_ignore("integer_division")
		var open := mini((now_ms - since_ms) / DAY_MS, CAP_DAYS - days)
		days += open
		gold += open * rate(age)
	return [gold, days]


## Ile ms do kolejnej pełnej doby okresu zaczętego w `since_ms` (0, gdy zegar stoi).
static func next_day_ms(since_ms: int, now_ms: int) -> int:
	if since_ms < 0:
		return 0
	return DAY_MS - posmod(maxi(now_ms - since_ms, 0), DAY_MS)
