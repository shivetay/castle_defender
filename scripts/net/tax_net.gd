class_name TaxNet
extends RefCounted
## Skrzynia Poborcy podatkowego (#372, ADR 0090): kontrakt stanu (`public.tax_status`, REST RPC) i odbioru
## (Edge Function `tax_claim`). Doby liczy serwer swoim zegarem, więc telefon tylko pokazuje stan z ostatniej
## odpowiedzi i odlicza od niej czas monotoniczny. Złoto dopisuje serwer do zamku (`castle_loot_pending`
## → `loot_applied`), a liczby z odpowiedzi są przycinane do granic z migracji.

const STATUS_PATH := "/rest/v1/rpc/tax_status"
const CLAIM_PATH := "/functions/v1/tax_claim"
## Odświeżanie stanu skrzyni przy otwartej grze (ADR 0090: co kilka minut).
const REFRESH_S := 300
## Granica złota w skrzyni: 7 dób po stawce ostatniej epoki VI (6 zł). Większa liczba z serwera to błąd.
const GOLD_MAX := TaxCollector.CAP_DAYS * 6
const DAY_S := 24 * 3600

const CLAIMED_PREFIX := "Podatki: "
const ERROR_TEXT := {
	"tax_empty": "Skrzynia jest pusta",
	"update_required": "Zaktualizuj grę",
	"network": "Skrzynia wymaga połączenia",
}


## Stan skrzyni z odpowiedzi `tax_status`.
class Status:
	extends RefCounted
	## Złoto do odebrania.
	var gold := 0
	## Pełne doby w skrzyni (0..CAP_DAYS).
	var days := 0
	## Stawka bieżącego okresu (zł na dobę).
	var rate := 1
	## Sekundy do następnej doby według serwera; -1: zegar stoi albo skrzynia pełna.
	var next_in_s := -1
	## Chwila odpowiedzi (Time.get_ticks_msec), od której odlicza się `next_in_s`.
	var at_ticks := 0

	func is_full() -> bool:
		return days >= TaxCollector.CAP_DAYS

	## Ile ms do następnej doby w chwili `ticks` (-1, gdy zegar stoi albo skrzynia pełna).
	func next_ms(ticks: int) -> int:
		if next_in_s < 0:
			return -1
		return maxi(next_in_s * 1000 - maxi(ticks - at_ticks, 0), 0)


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
	if s.gold < 0 or s.gold > GOLD_MAX or s.days < 0 or s.days > TaxCollector.CAP_DAYS or s.rate < 1:
		return null
	var next: Variant = r.get("next_in_s")
	s.next_in_s = clampi(_int(next, -1), 0, DAY_S) if next != null else -1
	s.at_ticks = ticks
	return s


## Odpowiedź `tax_claim`: {gold, days} albo pusty słownik, gdy zła.
static func parse_claim(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var d := data as Dictionary
	var gold := _int(d.get("gold"), -1)
	var days := _int(d.get("days"), -1)
	if gold < 1 or gold > GOLD_MAX or days < 0 or days > TaxCollector.CAP_DAYS:
		return {}
	return {"gold": gold, "days": days}


## Komunikat błędu odbioru dla gracza.
static func error_text(code: String) -> String:
	return Lang.t(str(ERROR_TEXT.get(code, Lang.t("Nie udało się odebrać podatków")))) as String


## Linia karty Poborcy: złoto w skrzyni i odliczanie do następnej doby. Bez odpowiedzi serwera (`known` false)
## prośba o sieć; serwer bez skrzyni (zegar rusza z zapisem zamku z gotowym Poborcą) daje stawkę i czekanie.
static func card_info(status: Status, rate: int, ticks: int, known: bool) -> String:
	if status == null:
		return Lang.t("Skrzynia: +%d zł/24 h od zapisu zamku") % rate if known else Lang.t("Skrzynia wymaga połączenia")
	if status.is_full():
		return Lang.t("Skrzynia pełna: %d zł, odbierz przy portrecie") % status.gold
	var next := status.next_ms(ticks)
	var wait := "" if next < 0 else Lang.t(", +%d zł za %s") % [status.rate, Hud.format_time(next)]
	return Lang.t("W skrzyni %d zł%s") % [status.gold, wait]


static func _int(v: Variant, fallback: int) -> int:
	if v is int:
		return v as int
	if v is float and is_finite(v as float):
		return int(v as float)
	return fallback
