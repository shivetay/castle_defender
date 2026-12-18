class_name GoldMine
extends RefCounted
## Kopalnia złota (#1036, ADR 0148): budynek złota z G30, jeden na zamek. Za każdy pełny cykl do wspólnej skrzyni
## z Poborcą wpada `gold_per_cycle(poziom)` złota, a skrzynia mieści czas cap_ms (7 dób, z Kantorem 10). Cykle liczy i złoto wypłaca
## serwer swoim zegarem (`public.tax_status`, `public.claim_tax`, kolumny `mine_*` tabeli `castle_tax`, migracja
## `*_gold_mine.sql`); zmiana poziomu zamyka okres (pełne cykle po starej stawce do skrzyni, niepełny przepada). Telefon
## tylko pokazuje stan z serwera. Ten sam rachunek jest tu (pending), żeby testy pilnowały zgodności z funkcją serwera.
## Gotowa Odlewnia złota (#1038, G31) dokłada FOUNDRY_GOLD do każdego cyklu (`bonus`, serwer: `castle_tax.mine_bonus`);
## Mennica (#1039, G32, ta sama Odlewnia od poziomu BuildingTypes.MINT_LEVEL) dokłada MINT_GOLD. Pojawienie się albo
## zniknięcie Odlewni i przebudowa na Mennicę zamykają okres jak zmiana poziomu. Gotowy Bank (#1041, Kantor od poziomu
## BuildingTypes.BANK_LEVEL) dokłada TaxCollector.BANK_PERCENT złota cykli: rachunek w setnych złotego (`cents`), wypłata
## całe złote w dół, a resztę setnych serwer przenosi dalej (`castle_tax.mine_cents`), jak resztę podatku Poborcy. Pojawienie
## się albo zniknięcie Banku zamyka okres jak zmiana poziomu. Zbadane Prawo targowe (#449, G7) dokłada tak samo
## TaxCollector.MARKET_PERCENT, ale jego zbadanie nie przerywa cyklu w toku. Liczby TYMCZASOWE.
## Cykl poziomów 1, 2 i 3 (ms); od poziomu 4 wzwyż cykl ostatniego wpisu (8 h).
const CYCLE_MS: Array[int] = [24 * 3600 * 1000, 16 * 3600 * 1000, 8 * 3600 * 1000]
## Złoto za cykl na poziomach 1–3; każdy poziom ponad BASE_LEVELS dokłada GROWTH_GOLD.
const BASE_GOLD := 2
const BASE_LEVELS := 3
const GROWTH_GOLD := 1
## Premia gotowej Odlewni złota (#1038): +1 zł na cykl Kopalni (3 zł zamiast 2 na poziomach 1–3), a Mennicy (#1039,
## Odlewnia od poziomu 7) +2 zł (4 zł zamiast 2). TYMCZASOWE.
const FOUNDRY_GOLD := 1
const MINT_GOLD := 2
## Najwyższy poziom Kopalni: 3 poziomy w każdej z 6 epok (BuildConfig.GOLD_LEVELS_PER_AGE).
const MAX_LEVEL := BuildConfig.GOLD_LEVELS_PER_AGE * Ages.COUNT
const DAY_MS := 24 * 3600 * 1000


## Ile czasu cykli mieści skrzynia (MINE_CAP_S w migracjach): TaxCollector.cap_days dób, z gotowym Kantorem (#1040,
## `exchange`) więcej.
static func cap_ms(exchange: bool) -> int:
	return TaxCollector.cap_days(exchange) * DAY_MS


## Długość cyklu poziomu `level` w ms (0 przed ukończeniem).
static func cycle_ms(level: int) -> int:
	if level < 1:
		return 0
	return CYCLE_MS[mini(level, CYCLE_MS.size()) - 1]


## Złoto za jeden cykl na poziomie `level` (0 przed ukończeniem): 2 zł do poziomu 3, potem +1 zł na poziom, plus premia
## budynków złota `bonus` (bonus_of: Odlewnia złota +1, Mennica +2).
static func gold_per_cycle(level: int, bonus: int = 0) -> int:
	if level < 1:
		return 0
	return BASE_GOLD + GROWTH_GOLD * maxi(level - BASE_LEVELS, 0) + maxi(bonus, 0)


## Złoto na dobę na poziomie `level` z premią `bonus` (do karty i statystyk, zaokrąglone w dół).
static func gold_per_day(level: int, bonus: int = 0) -> int:
	if level < 1:
		return 0
	@warning_ignore("integer_division")
	return gold_per_cycle(level, bonus) * DAY_MS / cycle_ms(level)


## Najwięcej złota w pełnej skrzyni: najwyższy poziom z premią Mennicy, pełne cykle w skrzyni z Kantorem, z premią Banku
## (#1041), Prawem targowym (#449) i resztą setnych z wcześniejszych rachunków. Większa liczba z serwera to błąd.
static func gold_max() -> int:
	@warning_ignore("integer_division")
	return (cap_ms(true) / cycle_ms(MAX_LEVEL) * gold_per_cycle(MAX_LEVEL, MINT_GOLD) * (100 + TaxCollector.bonus_percent(true, true)) + 99) / 100


## Złoto `open` cykli na poziomie `level` z premią `bonus` w setnych złotego, z Bankiem `bank` (#1041)
## i Prawem targowym `market` (#449) większe o TaxCollector.bonus_percent (jak w `public.tax_status` i `public.claim_tax`).
static func gold_cents(open: int, level: int, bonus: int, bank: bool, market: bool = false) -> int:
	return maxi(open, 0) * gold_per_cycle(level, bonus) * (100 + TaxCollector.bonus_percent(bank, market))


## Premia do cyklu Kopalni z Odlewni złota na poziomie `level` (jak w `private.mine_bonus`): od poziomu
## BuildingTypes.MINT_LEVEL Mennica (MINT_GOLD), od 1 Odlewnia (FOUNDRY_GOLD), plac budowy nic.
static func foundry_bonus(level: int) -> int:
	if level >= BuildingTypes.MINT_LEVEL:
		return MINT_GOLD
	return FOUNDRY_GOLD if level >= 1 else 0


## Premia do złota za cykl z budynków złota zamku (jak `private.mine_bonus`): foundry_bonus najwyższej Odlewni złota
## (ruina też się liczy, jak na serwerze), bez niej 0.
static func bonus_of(grid: BuildGrid) -> int:
	var best := 0
	for id: int in grid.kinds:
		if grid.kinds[id] == BuildingTypes.Kind.GOLD_FOUNDRY:
			best = maxi(best, foundry_bonus(int(grid.levels.get(id, 0))))
	return best


## Czy zamek ma gotowy Kantor (#1040, poziom 1+, ruina też się liczy, jak `private.chest_days` na serwerze): wtedy
## skrzynia Poborcy i Kopalni mieści TaxCollector.EXCHANGE_CAP_DAYS dób.
## Wyrocznia testów: lustro `private.chest_days` (pojemność liczy serwer, gra bierze `cap_days` z `tax_status`),
## bez wywołań w grze.
static func has_exchange(grid: BuildGrid) -> bool:
	for id: int in grid.kinds:
		if grid.kinds[id] == BuildingTypes.Kind.EXCHANGE and int(grid.levels.get(id, 0)) >= 1:
			return true
	return false


## Czy zamek ma gotowy Bank (#1041): Kantor na poziomie BuildingTypes.BANK_LEVEL+ (ruina też się liczy, jak
## `private.bank_percent` na serwerze). Wtedy złoto Poborcy i Kopalni jest większe o TaxCollector.BANK_PERCENT, a łup złota
## z zamku w PvP mniejszy (BattleResult.BANK_GOLD_LOOT_PERCENT).
static func has_bank(grid: BuildGrid) -> bool:
	for id: int in grid.kinds:
		if grid.kinds[id] == BuildingTypes.Kind.EXCHANGE and int(grid.levels.get(id, 0)) >= BuildingTypes.BANK_LEVEL:
			return true
	return false


## Poziom gotowej Kopalni w zamku (najwyższy, ruina też się liczy, jak na serwerze); 0 bez Kopalni albo z placem budowy.
static func level_of(grid: BuildGrid) -> int:
	var best := 0
	for id: int in grid.kinds:
		if grid.kinds[id] == BuildingTypes.Kind.GOLD_MINE:
			best = maxi(best, int(grid.levels.get(id, 0)))
	return best


## Pełne cykle bieżącego okresu od `since_ms` do `now_ms` na poziomie `level`, które mieszczą się w skrzyni (z Kantorem
## `exchange` większej) razem z czasem okresów zamkniętych `banked_ms` (jak `private.mine_open_cycles`). Zegar stoi
## (`since_ms` < 0): 0. Czas zamknięty ponad skrzynię bez Kantora (po jego utracie) zostaje, tylko nic nie dochodzi.
static func open_cycles(since_ms: int, level: int, banked_ms: int, now_ms: int, exchange: bool = false) -> int:
	var cycle := cycle_ms(level)
	if since_ms < 0 or cycle <= 0 or now_ms <= since_ms:
		return 0
	@warning_ignore("integer_division")
	return mini((now_ms - since_ms) / cycle, maxi(cap_ms(exchange) - clampi(banked_ms, 0, cap_ms(true)), 0) / cycle)


## Złoto Kopalni w skrzyni jak w `public.tax_status`: złoto okresów zamkniętych (`banked_gold`, po stawkach dawnych
## poziomów) i pełne cykle bieżącego okresu po stawce poziomu `level` z premią `bonus`, w skrzyni z Kantorem
## `exchange` (#1040) większej. Z Bankiem `bank` (#1041) i Prawem targowym `market` (#449) złoto cykli rośnie o TaxCollector.bonus_percent, liczone w setnych
## z resztą `cents` z wcześniejszych rachunków, całe złote w dół (reszta: `(cents + gold_cents(...)) % 100`). Zwraca
## [złoto, czas w skrzyni w ms].
static func pending(banked_gold: int, banked_ms: int, since_ms: int, level: int, now_ms: int, bonus: int = 0,
		exchange: bool = false, bank: bool = false, cents: int = 0,
		market: bool = false) -> Array[int]:
	var open := open_cycles(since_ms, level, banked_ms, now_ms, exchange)
	@warning_ignore("integer_division")
	return [maxi(banked_gold, 0) + (clampi(cents, 0, 99) + gold_cents(open, level, bonus, bank, market)) / 100,
			clampi(banked_ms, 0, cap_ms(true)) + open * cycle_ms(level)]


## Ile ms do kolejnego cyklu okresu zaczętego w `since_ms` (0, gdy zegar stoi).
static func next_cycle_ms(since_ms: int, level: int, now_ms: int) -> int:
	var cycle := cycle_ms(level)
	if since_ms < 0 or cycle <= 0:
		return 0
	return cycle - posmod(maxi(now_ms - since_ms, 0), cycle)
