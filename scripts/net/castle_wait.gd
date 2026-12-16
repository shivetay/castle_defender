class_name CastleWait
extends RefCounted
## Żądanie czeka na zapis zamku: atak, zwiad na gracza, odbiór w sklepie, poczcie i z Daru władcy. Serwer sprawdza armię, zwiadowców i złoto
## z kopii zamku, więc np. jednostka wyszkolona przed chwilą musi tam być, zanim pójdzie `start_attack`; inaczej
## serwer odmawia (`army_not_owned`).

## Najdłuższe czekanie (ms). Potem żądanie idzie mimo to, a decyduje serwer.
const TIMEOUT_MS := 5000

var _then := Callable()
var _stamp := 0
var _until_ms := 0


func is_waiting() -> bool:
	return _then.is_valid()


## Wysyła zamek od razu i woła `then`, gdy jego stan z tej chwili jest na serwerze (od razu, gdy już tam jest).
func start(net: SupabaseClient, now_ms: int, then: Callable) -> void:
	_then = then
	_stamp = net.castle_stamp
	_until_ms = now_ms + TIMEOUT_MS
	net.flush()
	tick(net, now_ms)


## Porzuca czekanie: żądanie nie pójdzie.
func cancel() -> void:
	_then = Callable()


## Co klatkę: koniec czekania po zapisie, po TIMEOUT_MS albo gdy zapisu i tak nie będzie.
func tick(net: SupabaseClient, now_ms: int) -> void:
	if not is_waiting():
		return
	if net.is_castle_saved(_stamp) or not net.is_castle_unsent() or now_ms >= _until_ms:
		var then := _then
		_then = Callable()
		then.call()
