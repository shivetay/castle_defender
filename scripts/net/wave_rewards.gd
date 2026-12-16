class_name WaveRewards
extends RefCounted
## Licznik nagród za fale Oblężenia po samouczku (#1156, ADR 0104): kontrakt `public.wave_rewards_status` (REST RPC).
## Limit (kroczące 24 h) liczy i egzekwuje serwer swoim zegarem. Telefon pokazuje stan z ostatniej odpowiedzi i odlicza
## od niej czas monotoniczny, więc źle ustawiony zegar telefonu niczego nie zmienia.

const STATUS_PATH := "/rest/v1/rpc/wave_rewards_status"
## Odświeżanie licznika przy otwartej grze; poza tym przy otwarciu okna Oblężenia i po każdej fali.
const REFRESH_S := 900
## Najdłuższy czas do następnej nagrody (kroczące 24 h), z sekundą zapasu na zapis w godzinach i minutach.
const MAX_WAIT_S := 24 * 3600 - 1
const COUNT_TEXT := "Nagrody fal: %d/%d"
const LIMITED_TEXT := "Fala bez nagrody, następna za %s"

## Nagrodzone fale z ostatnich 24 h.
var used := 0
## Limit nagród w 24 h; 0: serwer nie ma limitu.
var limit := 0
## Sekundy do następnej nagrody według serwera; 0: dostępna od razu.
var next_in_s := 0
## Chwila odpowiedzi (Time.get_ticks_msec), od której odlicza się `next_in_s`.
var at_ticks := 0


## Licznik z odpowiedzi serwera (tablica z jednym wierszem) odebranej w chwili `ticks`; null przy złym kształcie.
static func parse(data: Variant, ticks: int) -> WaveRewards:
	var row: Variant = (data as Array)[0] if data is Array and not (data as Array).is_empty() else null
	if not row is Dictionary:
		return null
	var d := row as Dictionary
	if not _is_number(d.get("used")) or not d.has("daily_limit"):
		return null
	var out := WaveRewards.new()
	out.used = maxi(0, int(d["used"]))
	out.limit = maxi(0, int(d["daily_limit"])) if _is_number(d["daily_limit"]) else 0
	out.next_in_s = clampi(int(d["next_in_s"]), 0, MAX_WAIT_S) if _is_number(d.get("next_in_s")) else 0
	out.at_ticks = ticks
	return out


## Sekundy do następnej nagrody w chwili `ticks` (0: dostępna).
func wait_s(ticks: int) -> int:
	@warning_ignore("integer_division")
	return maxi(0, next_in_s - maxi(0, ticks - at_ticks) / 1000)


## Czy fala wygrana w chwili `ticks` nie da nagrody, bo limit jest wyczerpany.
func is_exhausted(ticks: int) -> bool:
	return limit > 0 and used >= limit and wait_s(ticks) > 0


## „Nagrody fal: 3/5” albo pusty tekst bez limitu. Gdy czas oczekiwania minął, jedna nagroda już wróciła.
func count_text(ticks: int) -> String:
	if limit <= 0:
		return ""
	var now_used := mini(used, limit if is_exhausted(ticks) else limit - 1)
	return Lang.t(COUNT_TEXT) % [now_used, limit]


## „Fala bez nagrody, następna za 3 h 20 min”.
func limited_text(ticks: int) -> String:
	return Lang.t(LIMITED_TEXT) % SeasonText.duration(wait_s(ticks))


static func _is_number(v: Variant) -> bool:
	return v is int or v is float
