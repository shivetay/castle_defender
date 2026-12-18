class_name TaxCollector
extends RefCounted
## Poborca podatkowy (#372, ADR 0090): stałe źródło złota. Za każdą pełną dobę od ukończenia budynku do skrzyni
## wpada `rate(epoka zamku)` złota, najwyżej za cap_days dób (CAP_DAYS, z gotowym Kantorem EXCHANGE_CAP_DAYS). Doby liczy i złoto wypłaca serwer
## (`public.tax_status`, `public.claim_tax`, migracja `*_tax_collector.sql`) swoim zegarem; telefon pokazuje stan
## skrzyni z serwera (Status) i dopisuje złoto dopiero z odpowiedzi serwera (`loot_applied`). Liczby TYMCZASOWE.
## Ten sam rachunek jest tu (pending), żeby testy pilnowały zgodności z funkcją serwera.

## Ile dób mieści skrzynia (TAX_CAP_DAYS w migracji), a ile z gotowym Kantorem (#1040, G33, ADR 0148): skrzynia jest
## wspólna z Kopalnią złota, więc ta sama liczba dób dotyczy obu (GoldMine.cap_ms). TYMCZASOWE.
const CAP_DAYS := 7
const EXCHANGE_CAP_DAYS := 10
## Doba w ms (pełne doby od zegara Poborcy).
const DAY_MS := 24 * 3600 * 1000
## Podatek Poborcy (#1037, ADR 0148): stawki w punktach procentowych złota Poborcy (TAX_PERCENTS w migracji
## `*_tax_rate.sql`). Stawkę trzyma serwer, a zmiana najwcześniej CHANGE_COOLDOWN_MS po poprzedniej. Każdy punkt
## to BattleConfig.TAX_MORALE_PER_PERCENT morale załogi mniej na start bitwy obrony. TYMCZASOWE.
const PERCENTS: Array[int] = [0, 5, 10]
const MAX_PERCENT := 10
const CHANGE_COOLDOWN_MS := DAY_MS
## Bank (#1041, G15, ADR 0148): gotowy Kantor na poziomie BuildingTypes.BANK_LEVEL+ dokłada BANK_PERCENT punktów
## procentowych do złota Poborcy i Kopalni złota (`castle_tax.bank_percent` na serwerze). Z podatkiem składa się
## dodawaniem: Poborca daje (100 + podatek + BANK_PERCENT)% stawki epoki. TYMCZASOWE.
const BANK_PERCENT := 20
## Prawo targowe (#449, G7, ADR 0148): zbadana technologia dokłada MARKET_PERCENT punktów procentowych do złota Poborcy
## i Kopalni złota, dodawane do podatku i Banku (na serwerze w tej samej kolumnie `castle_tax.bank_percent`). TYMCZASOWE.
const MARKET_PERCENT := 2


## Blokada zmiany podatku w pełnych godzinach, do tekstów (karta, komunikaty, Wiki).
static func cooldown_hours() -> int:
	@warning_ignore("integer_division")
	return CHANGE_COOLDOWN_MS / (3600 * 1000)


## Ile dób mieści skrzynia: z gotowym Kantorem (`exchange`, GoldMine.has_exchange) EXCHANGE_CAP_DAYS, inaczej CAP_DAYS.
## Serwer bierze ją z zapisu zamku (`castle_tax.chest_days`) i podaje w `tax_status.cap_days`.
static func cap_days(exchange: bool) -> int:
	return EXCHANGE_CAP_DAYS if exchange else CAP_DAYS


## Stała premia do złota skrzyni w punktach procentowych: z gotowym Bankiem (`bank`, GoldMine.has_bank) BANK_PERCENT,
## a ze zbadanym Prawem targowym (`market`, G7) jeszcze MARKET_PERCENT. Serwer bierze obie z zapisu zamku
## (`private.bank_percent`, `private.market_percent`) i trzyma ich sumę w `castle_tax.bank_percent`.
static func bonus_percent(bank: bool, market: bool = false) -> int:
	return (BANK_PERCENT if bank else 0) + (MARKET_PERCENT if market else 0)


## Złoto za dobę w epoce zamku `age` (0 = epoka I): 1 zł × numer epoki (I: 1 … IV: 4, docelowo VI: 6).
static func rate(age: int) -> int:
	return maxi(age, 0) + 1


## Złoto Poborcy w setnych złotego za `days` pełnych dób w epoce `age` z podatkiem `percent` (`private.tax_gold_cents`)
## z Bankiem `bank` (#1041) i Prawem targowym `market` (#449): doby × stawka epoki × (100 + podatek + bonus_percent). Wypłata bierze całe złote w dół, a resztę setnych serwer przenosi dalej.
## Wyrocznia testów: lustro rachunku w SQL (złoto liczy i wypłaca serwer), bez wywołań w grze.
static func gold_cents(days: int, age: int, percent: int, bank: bool = false, market: bool = false) -> int:
	return maxi(days, 0) * rate(age) * (100 + percent_from(percent) + bonus_percent(bank, market))


## Stawka podatku z danych serwera (kopia zamku obrońcy, `tax_status`): znana stawka z PERCENTS, inaczej 0.
static func percent_from(v: Variant) -> int:
	var n := -1
	if v is int:
		n = v as int
	elif v is float and float(v) == floorf(float(v)):
		n = int(v as float)
	return n if PERCENTS.has(n) else 0


## Czy zamek ma gotowego Poborcę (poziom 1, nie plac budowy). Ruina też się liczy, jak na serwerze.
static func has_collector(grid: BuildGrid) -> bool:
	for id: int in grid.kinds:
		if grid.kinds[id] == BuildingTypes.Kind.TAX_COLLECTOR and grid.levels.get(id, 0) >= 1:
			return true
	return false


## Złoto w skrzyni jak `private.tax_pending` na serwerze: doby zamknięte wcześniej (`banked_days`, `banked_gold`,
## po stawkach dawnych epok) i pełne doby bieżącego okresu od `since_ms` po stawce epoki `age`, razem najwyżej
## cap_days dób (z Kantorem `exchange` więcej; doby zamknięte ponad skrzynię po utracie Kantora zostają). `since_ms` < 0: zegar stoi (brak Poborcy). Podatek `percent` (#1037) dolicza się do dób bieżącego
## okresu (z Bankiem `bank` i Prawem targowym `market` także bonus_percent), a `cents` to reszta setnych z wcześniejszych rachunków;
## złoto całe w dół. Zwraca [złoto, doby, reszta setnych].
## Wyrocznia testów: lustro `public.tax_status` / `public.claim_tax` (złoto liczy serwer), bez wywołań w grze.
static func pending(banked_gold: int, banked_days: int, since_ms: int, age: int, now_ms: int, percent: int = 0,
		cents: int = 0, exchange: bool = false, bank: bool = false, market: bool = false) -> Array[int]:
	var days := clampi(banked_days, 0, EXCHANGE_CAP_DAYS)
	var gold := maxi(banked_gold, 0)
	var open := 0
	if since_ms >= 0 and now_ms > since_ms:
		@warning_ignore("integer_division")
		open = mini((now_ms - since_ms) / DAY_MS, maxi(cap_days(exchange) - days, 0))
	var total := clampi(cents, 0, 99) + gold_cents(open, age, percent, bank, market)
	@warning_ignore("integer_division")
	return [gold + total / 100, days + open, total % 100]


## Ile ms do kolejnej pełnej doby okresu zaczętego w `since_ms` (0, gdy zegar stoi).
static func next_day_ms(since_ms: int, now_ms: int) -> int:
	if since_ms < 0:
		return 0
	return DAY_MS - posmod(maxi(now_ms - since_ms, 0), DAY_MS)
