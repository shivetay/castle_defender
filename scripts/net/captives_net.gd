class_name CaptivesNet
extends RefCounted
## Jeńcy (#1424, ADR 0256): reguły i kontrakt Edge Function `captives` (`{"action": "status"}` albo `{"action": "send",
## "count": n, "key": uuid}`). Jeńców za wygrany atak na gracza dopisuje serwer, gdy atak dostaje skutki, a telefon tylko
## pokazuje stan z ostatniej odpowiedzi. Wysłani jeńcy od razu skracają budowę w toku, jak skrócenie ze sklepu: minuty
## liczy serwer, telefon stosuje je z odpowiedzi. Liczby TYMCZASOWE, te same co w migracji `*_captives.sql`.

const PATH := "/functions/v1/captives"
enum Action { NONE, STATUS, SEND }
## Jeńcy za gwiazdkę wygranego ataku na gracza; bez Odwetu i zamków-botów.
const PER_STAR := 2
const PER_ATTACK_MAX := 3 * PER_STAR
## Najwięcej zdobytych na dobę (Europe/Warsaw) i trzymanych w zamku.
const DAY_MAX := 24
const HELD_MAX := 30
## Praca jednego jeńca: minuty razy numer epoki zamku (I = 1).
const MINUTES_PER_AGE := 5
## Złoto za jedno wysłanie, bez względu na liczbę jeńców; zdejmuje je serwer.
const SEND_GOLD := 15
## Odświeżanie stanu przy otwartej grze.
const REFRESH_S := 600

const GAIN_TEXT := "Jeńcy: +%d"
const GAIN_NONE_TEXT := "Jeńcy: limit"
const TARGET_TEXT := "Za wygraną do %d jeńców"
const TARGET_NONE_TEXT := "Limit jeńców"
const SEND_TEXT := "Jeńcy do budowy: %d (%s) za %d Zł"
const SENT_TEXT := "Jeńcy pomogli w budowie: %s"
const ERROR_TEXT := {
	"no_build": "Nic się nie buduje",
	"not_enough_captives": "Nie masz tylu jeńców",
	"no_gold": "Brakuje złota",
	"season_reset_pending": "Zaczyna się nowy sezon",
	"update_required": "Zaktualizuj grę",
	"network": "Jeńcy czekają na gońca",
}


## Stan z akcji `status`.
class Status:
	extends RefCounted
	var held := 0
	## Ilu jeńców można jeszcze zdobyć w tej dobie.
	var day_left := DAY_MAX
	## Ostatni rozstrzygnięty atak z jeńcami i ilu naprawdę doszło (limity mogą uciąć).
	var last_attack := ""
	var last_gain := 0

	## Ilu jeńców najwyżej da następny atak.
	func next_max() -> int:
		return maxi(0, mini(PER_ATTACK_MAX, mini(day_left, HELD_MAX - held)))


## Praca `count` jeńców w minutach w epoce zamku `age` (0 = I).
static func minutes(count: int, age: int) -> int:
	return count * MINUTES_PER_AGE * (age + 1)


## Ilu z `held` jeńców ma sens wysłać do budowy, której zostało `left_ms`: nadmiar pracy by przepadł.
static func useful(held: int, left_ms: int, age: int) -> int:
	var one := minutes(1, age) * 60000
	@warning_ignore("integer_division")
	return mini(held, (maxi(left_ms, 0) + one - 1) / one)


static func status_body() -> String:
	return JSON.stringify({"action": "status"})


static func send_body(count: int, key: String) -> String:
	return JSON.stringify({"action": "send", "count": count, "key": key})


## Losowy klucz żądania (UUID v4): powtórka z tym samym kluczem nie zużywa jeńców ani złota drugi raz. Nie ma wpływu na świat gry.
static func new_key() -> String:
	var b := Crypto.new().generate_random_bytes(16)
	b[6] = b[6] & 0x0f | 0x40
	b[8] = b[8] & 0x3f | 0x80
	var h := b.hex_encode()
	return "-".join([h.substr(0, 8), h.substr(8, 4), h.substr(12, 4), h.substr(16, 4), h.substr(20)])


## Stan z odpowiedzi `status` albo null, gdy odpowiedź jest zła.
static func parse_status(data: Variant) -> Status:
	if not data is Dictionary:
		return null
	var d := data as Dictionary
	var s := Status.new()
	s.held = _int(d.get("held"))
	s.day_left = _int(d.get("day_left"))
	s.last_gain = _int(d.get("last_gain"))
	if s.held < 0 or s.held > HELD_MAX or s.day_left < 0 or s.day_left > DAY_MAX or s.last_gain < 0 \
			or s.last_gain > PER_ATTACK_MAX:
		return null
	var attack: Variant = d.get("last_attack")
	s.last_attack = attack as String if attack is String and AdNet.is_uuid(attack as String) else ""
	return s


## Odpowiedź `send`: (ilu zostało, minuty skrócenia) albo (-1, 0), gdy zła.
static func parse_send(data: Variant) -> Vector2i:
	if not data is Dictionary:
		return Vector2i(-1, 0)
	var held := _int((data as Dictionary).get("held"))
	var work := _int((data as Dictionary).get("build_minutes"))
	if held < 0 or held > HELD_MAX or work < 1 or work > minutes(HELD_MAX, Ages.COUNT - 1):
		return Vector2i(-1, 0)
	return Vector2i(held, work)


static func gain_text(gain: int) -> String:
	return Lang.t(GAIN_TEXT) % gain if gain > 0 else Lang.t(GAIN_NONE_TEXT)


## Zapowiedź przy wybranym celu Wyprawy; pusta dla zamku-bota, Odwetu i bez stanu z serwera.
static func target_text(status: Status, target: TargetSearch.Target) -> String:
	if status == null or target == null or target.is_bot or not target.revenge_of.is_empty():
		return ""
	return Lang.t(TARGET_TEXT) % status.next_max() if status.next_max() > 0 else Lang.t(TARGET_NONE_TEXT)


static func error_text(code: String) -> String:
	return Lang.t(str(ERROR_TEXT.get(code, "Nie udało się wysłać jeńców")))


static func _int(v: Variant) -> int:
	if v is int:
		return v as int
	if v is float and is_finite(v as float) and (v as float) == floorf(v as float):
		return int(v as float)
	return -1
