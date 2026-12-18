class_name TaxNet
extends RefCounted
## Skrzynia złota (#372, ADR 0090; Kopalnia złota #1036, ADR 0148): kontrakt stanu (`public.tax_status`, REST RPC)
## i odbioru (Edge Function `tax_claim`). Skrzynia jest wspólna dla Poborcy podatkowego i Kopalni złota: jeden odbiór
## zbiera oba złota. Doby i cykle liczy serwer swoim zegarem, więc telefon tylko pokazuje stan z ostatniej
## odpowiedzi i odlicza od niej czas monotoniczny. Złoto dopisuje serwer do zamku (`castle_loot_pending`
## → `loot_applied`), a liczby z odpowiedzi są przycinane do granic z migracji.

const STATUS_PATH := "/rest/v1/rpc/tax_status"
const CLAIM_PATH := "/functions/v1/tax_claim"
## Zmiana podatku Poborcy (#1037): Edge Function `tax_set` z treścią `{"percent": n}`.
const SET_PATH := "/functions/v1/tax_set"
## Odświeżanie stanu skrzyni przy otwartej grze (ADR 0090: co kilka minut).
const REFRESH_S := 300
## Granica złota Poborcy w skrzyni: 10 dób skrzyni z Kantorem (#1040) po stawce ostatniej epoki VI (6 zł) z najwyższym
## podatkiem (#1037), premią Banku (#1041), Prawem targowym (#449) i resztą setnych z wcześniejszych rachunków. Większa liczba z serwera to błąd.
@warning_ignore("integer_division")
const GOLD_MAX := (TaxCollector.EXCHANGE_CAP_DAYS * 6 * (100 + TaxCollector.MAX_PERCENT + TaxCollector.BANK_PERCENT
		+ TaxCollector.MARKET_PERCENT) + 99) / 100
const DAY_S := 24 * 3600

const CLAIMED_PREFIX := "Skrzynia złota: "
const ERROR_TEXT := {
	"tax_empty": "Skrzynia jest pusta",
	"update_required": "Zaktualizuj grę",
	"network": "Skrzynia czeka na gońca",
	"tax_cooldown": "Podatek zmienisz raz na %d h",
	"tax_unchanged": "Taki podatek już obowiązuje",
	"no_tax_collector": "Podatek pobiera gotowy Poborca",
}


## Stan skrzyni z odpowiedzi `tax_status`.
class Status:
	extends RefCounted
	## Złoto Poborcy do odebrania.
	var gold := 0
	## Pełne doby w skrzyni (0..EXCHANGE_CAP_DAYS; po utracie Kantora może być ich więcej niż `cap_days`).
	var days := 0
	## Ile dób mieści skrzynia według serwera (#1040): TaxCollector.CAP_DAYS, z gotowym Kantorem EXCHANGE_CAP_DAYS.
	var cap_days := TaxCollector.CAP_DAYS
	## Stawka bieżącego okresu (zł na dobę).
	var rate := 1
	## Sekundy do następnej doby według serwera; -1: zegar stoi albo skrzynia pełna.
	var next_in_s := -1
	## Złoto Kopalni złota do odebrania (#1036).
	var mine_gold := 0
	## Złoto Kopalni za cykl (0: bez Kopalni albo zegar stoi).
	var mine_rate := 0
	## Sekundy do następnego cyklu Kopalni według serwera; -1: zegar stoi albo skrzynia pełna.
	var mine_next_in_s := -1
	## Podatek Poborcy w punktach procentowych (#1037, TaxCollector.PERCENTS).
	var percent := 0
	## Sekundy do chwili, od której wolno zmienić podatek według serwera; -1: można już teraz.
	var change_in_s := -1
	## Chwila odpowiedzi (Time.get_ticks_msec), od której odlicza się `next_in_s`, `mine_next_in_s` i `change_in_s`.
	var at_ticks := 0

	func is_full() -> bool:
		return days >= cap_days

	## Całe złoto w skrzyni: Poborca i Kopalnia (ikona skrzyni przy portrecie i karta Poborcy).
	func total() -> int:
		return gold + mine_gold

	## Ile ms do następnej doby w chwili `ticks` (-1, gdy zegar stoi albo skrzynia pełna).
	func next_ms(ticks: int) -> int:
		return _left_ms(next_in_s, ticks)

	## Ile ms do następnego cyklu Kopalni w chwili `ticks` (-1, gdy zegar stoi albo skrzynia pełna).
	func mine_next_ms(ticks: int) -> int:
		return _left_ms(mine_next_in_s, ticks)

	## Ile ms do chwili, od której wolno zmienić podatek, w chwili `ticks` (0: można już teraz).
	func change_ms(ticks: int) -> int:
		return maxi(_left_ms(change_in_s, ticks), 0)

	func _left_ms(in_s: int, ticks: int) -> int:
		if in_s < 0:
			return -1
		return maxi(in_s * 1000 - maxi(ticks - at_ticks, 0), 0)


## Stan z odpowiedzi `tax_status` (tablica z jednym wierszem) albo null: brak wiersza (zamek bez Poborcy) albo zły
## wiersz. `ticks`: chwila odpowiedzi.
static func parse_status(rows: Variant, ticks: int) -> Status:
	if not rows is Array or (rows as Array).is_empty() or not (rows as Array)[0] is Dictionary:
		return null
	var r := (rows as Array)[0] as Dictionary
	var s := Status.new()
	s.gold = _int(r.get("gold"), -1)
	s.days = _int(r.get("days"), -1)
	s.rate = _int(r.get("rate"), -1)
	if s.gold < 0 or s.gold > GOLD_MAX or s.days < 0 or s.days > TaxCollector.EXCHANGE_CAP_DAYS or s.rate < 1:
		return null
	# pojemność skrzyni (#1040): tylko znane liczby; starszy serwer bez kolumny to skrzynia bez Kantora
	s.cap_days = _int(r.get("cap_days", TaxCollector.CAP_DAYS), -1)
	if s.cap_days != TaxCollector.CAP_DAYS and s.cap_days != TaxCollector.EXCHANGE_CAP_DAYS:
		return null
	var next: Variant = r.get("next_in_s")
	s.next_in_s = clampi(_int(next, -1), 0, DAY_S) if next != null else -1
	# Kopalnia złota (#1036): starszy serwer bez kolumn `mine_*` to zamek bez Kopalni
	s.mine_gold = _int(r.get("mine_gold", 0), -1)
	s.mine_rate = _int(r.get("mine_rate", 0), -1)
	if s.mine_gold < 0 or s.mine_gold > GoldMine.gold_max() or s.mine_rate < 0 \
			or s.mine_rate > GoldMine.gold_per_cycle(GoldMine.MAX_LEVEL, GoldMine.MINT_GOLD):
		return null
	var mine_next: Variant = r.get("mine_next_in_s")
	s.mine_next_in_s = clampi(_int(mine_next, -1), 0, DAY_S) if mine_next != null else -1
	# podatek (#1037): starszy serwer bez kolumn `tax_*` to zamek bez podatku
	s.percent = _int(r.get("tax_percent", 0), -1)
	if not TaxCollector.PERCENTS.has(s.percent):
		return null
	var change: Variant = r.get("tax_change_in_s")
	s.change_in_s = clampi(_int(change, -1), 0, DAY_S) if change != null else -1
	s.at_ticks = ticks
	return s


## Odpowiedź `tax_claim`: {gold, days} albo pusty słownik, gdy zła. Złoto to suma Poborcy i Kopalni złota.
static func parse_claim(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var d := data as Dictionary
	var gold := _int(d.get("gold"), -1)
	var days := _int(d.get("days"), -1)
	if gold < 1 or gold > GOLD_MAX + GoldMine.gold_max() or days < 0 or days > TaxCollector.EXCHANGE_CAP_DAYS:
		return {}
	return {"gold": gold, "days": days}


## Odpowiedź `tax_set` (#1037): nowa stawka albo -1, gdy zła.
static func parse_set(data: Variant) -> int:
	if not data is Dictionary:
		return -1
	var p := _int((data as Dictionary).get("percent"), -1)
	return p if TaxCollector.PERCENTS.has(p) else -1


## Komunikat błędu odbioru albo zmiany podatku dla gracza.
static func error_text(code: String) -> String:
	var text := Lang.t(str(ERROR_TEXT.get(code, Lang.t("Nie udało się odebrać podatków")))) as String
	return text % TaxCollector.cooldown_hours() if code == "tax_cooldown" else text


## Linia karty Poborcy: całe złoto w skrzyni (także z Kopalni złota, jak przy portrecie) i odliczanie do następnej
## doby. Gdy Poborca ma już komplet dób, a Kopalnia jeszcze dokłada, skrzynia nie jest pełna. Bez odpowiedzi serwera
## (`known` false) prośba o sieć; serwer bez skrzyni (zegar rusza z zapisem zamku z gotowym Poborcą) daje stawkę
## i czekanie.
static func card_info(status: Status, rate: int, ticks: int, known: bool) -> String:
	if status == null:
		return Lang.t("Skrzynia: +%d Zł/24 h od zapisu zamku") % rate if known else Lang.t("Skrzynia czeka na gońca")
	if status.is_full():
		if status.mine_next_in_s >= 0:
			return Lang.t("W skrzyni %d Zł, Poborca ma komplet: odbierz") % status.total()
		return Lang.t("Skrzynia pełna: %d Zł, odbierz przy portrecie") % status.total()
	var next := status.next_ms(ticks)
	var wait := "" if next < 0 else Lang.t(", +%d Zł za %s") % [status.rate, Hud.format_time(next)]
	return Lang.t("W skrzyni %d Zł%s") % [status.total(), wait]


## Linia podatku na karcie Poborcy (#1037): stawka, kara morale załogi i, w trakcie blokady, czas do następnej zmiany.
## Bez stanu z serwera pusta.
static func tax_card_info(status: Status, ticks: int) -> String:
	if status == null:
		return ""
	var text := Lang.t("Podatek +%d%%: morale załogi −%d") % [status.percent,
			status.percent * BattleConfig.TAX_MORALE_PER_PERCENT] if status.percent > 0 \
			else Lang.t("Bez podatku: %s złota za morale") % " / ".join(raise_labels())
	var wait := status.change_ms(ticks)
	return text if wait <= 0 else text + Lang.t(", zmiana za %s") % Hud.format_time(wait)


## Napisy stawek powyżej zera (TaxCollector.PERCENTS), np. „+5%”, „+10%”.
static func raise_labels() -> PackedStringArray:
	var out := PackedStringArray()
	for p: int in TaxCollector.PERCENTS:
		if p > 0:
			out.append(Hud.tax_label(p))
	return out


## Linia karty Kopalni złota (#1036): złoto Kopalni w skrzyni i odliczanie do następnego cyklu. Bez odpowiedzi serwera
## (`known` false) prośba o sieć; serwer bez zegara Kopalni (rusza z zapisem zamku z gotową Kopalnią) daje stawkę
## poziomu `level` z premią Odlewni złota `bonus` (#1038) i czekanie.
static func mine_card_info(status: Status, level: int, ticks: int, known: bool, bonus: int = 0) -> String:
	if not known:
		return Lang.t("Skrzynia czeka na gońca")
	if status == null or status.mine_rate <= 0:
		return Lang.t("Skrzynia: +%d Zł co %s od zapisu zamku") % [GoldMine.gold_per_cycle(level, bonus),
				Hud.format_time(GoldMine.cycle_ms(level))]
	var next := status.mine_next_ms(ticks)
	if next < 0:
		return Lang.t("Skrzynia pełna: %d Zł z kopalni, odbierz przy portrecie") % status.mine_gold
	return Lang.t("Z kopalni %d Zł, +%d Zł za %s") % [status.mine_gold, status.mine_rate, Hud.format_time(next)]


static func _int(v: Variant, fallback: int) -> int:
	if v is int:
		return v as int
	if v is float and is_finite(v as float):
		return int(v as float)
	return fallback
