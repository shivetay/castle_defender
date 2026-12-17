class_name NewcomerNet
extends RefCounted
## Ochrona nowego gracza (#1124, ADR 0166, ADR 0181): kontrakt stanu (`public.newcomer_protection_left`, REST RPC) i rezygnacji
## przy wyłączeniu samouczka (`public.end_newcomer_protection`). Początek i koniec liczy serwer swoim zegarem, telefon
## dostaje same sekundy do końca i może ochronę tylko skończyć.

const LEFT_PATH := "/rest/v1/rpc/newcomer_protection_left"
const END_PATH := "/rest/v1/rpc/end_newcomer_protection"
## Stan nieznany: jeszcze bez odpowiedzi serwera.
const UNKNOWN := -1
## Zgoda na utratę ochrony wyrażona, zanim telefon dostał konto: dotyczy konta, które powstanie.
const NO_ACCOUNT := "*"
## Najwięcej, ile podaje serwer: także wtedy, gdy ochrona czeka na gotowość zamku i nie ma końca.
const FULL_S := 24 * 3600
const ENDED_TITLE := "Koniec ochrony"
const ENDED_LINES: Array[String] = ["Inni gracze mogą Cię teraz atakować.", "Ustaw wojsko w trybie Obrona."]
## Odświeżanie stanu, dopóki ochrona trwa; po jej końcu stan się już nie zmieni.
const REFRESH_S := 300


## Sekundy ochrony z odpowiedzi serwera (liczba); cokolwiek innego to UNKNOWN.
static func parse_left(data: Variant) -> int:
	if not (data is float or data is int):
		return UNKNOWN
	return clampi(int(data), 0, FULL_S)


## Czy przed wyłączeniem samouczka ostrzec o utracie ochrony: także przy nieznanym stanie, bo rezygnacja dojdzie
## do serwera po połączeniu.
static func warns(left_s: int) -> bool:
	return left_s != 0


## Czy powiedzieć graczowi, że ochrona się skończyła: telefon widział ją na koncie `user` (`seen` z profilu), a już jej nie
## ma. Profil pamięta to także wtedy, gdy ochrona skończyła się przy zamkniętej grze.
static func ended_unseen(seen: String, user: String, left_s: int) -> bool:
	return left_s == 0 and not user.is_empty() and seen == user


## Konto, które zgodziło się stracić ochronę, w postaci do zapisu w profilu.
static func given_up_by(user: String) -> String:
	return user if not user.is_empty() else NO_ACCOUNT


## Czy zapisana zgoda `given_up` (pusta: brak) dotyczy konta `user`. Zgoda z innego konta na tym telefonie nie działa.
static func is_given_up(given_up: String, user: String) -> bool:
	return not user.is_empty() and (given_up == user or given_up == NO_ACCOUNT)
