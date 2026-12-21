class_name AttackShield
extends RefCounted
## Tarcza przy portrecie władcy (#1234): czy innego gracza nie wpuści do zamku ochrona i ile to jeszcze potrwa. Łączy
## ochronę nowego gracza (NewcomerNet) z tarczą po obronie (`public.shield_left`, REST RPC, 8 h po dużych zniszczeniach,
## z Niezłomnym 12 h).
## Serwer podaje same sekundy do końca, a telefon odlicza je od chwili odpowiedzi (Time.get_ticks_msec), więc data
## ustawiona w telefonie nie ma znaczenia.

const LEFT_PATH := "/rest/v1/rpc/shield_left"
## Najwięcej, ile trwa tarcza po obronie: z Niezłomnym (#644) STALWART_SHIELD_HOURS zamiast BattleResult.SHIELD_HOURS.
const MAX_S := RulerPerks.STALWART_SHIELD_HOURS * 3600
## Co ile gra pyta o tarczę: atak może przyjść w każdej chwili.
const REFRESH_S := 300
const TITLE := "Ochrona przed atakiem"
const LEFT_TEXT := "Jeszcze %s"
## Ochrona nowego gracza bez stałego końca (ADR 0181).
const READY_TEXT := "Trwa, aż zamek będzie gotowy"

## Konto, którego dotyczy stan; stan innego konta zeruje poprzedni.
var _user := ""
## Ochrona nowego gracza czeka na gotowość zamku, więc nie ma czego odliczać.
var _until_ready := false
## Końce ochrony na zegarze Time.get_ticks_msec; 0: nie ma jej.
var _newcomer_end := 0
var _shield_end := 0


## Sekundy tarczy z odpowiedzi serwera (liczba); cokolwiek innego to NewcomerNet.UNKNOWN.
static func parse_left(data: Variant) -> int:
	if not (data is float or data is int):
		return NewcomerNet.UNKNOWN
	return clampi(int(data), 0, MAX_S)


## Ochrona nowego gracza konta `user`: `left_s` sekund od chwili `ticks`. Pełne FULL_S serwer podaje, dopóki ochrona
## czeka na gotowość zamku.
func set_newcomer(user: String, left_s: int, ticks: int) -> void:
	_use(user)
	_until_ready = left_s >= NewcomerNet.FULL_S
	_newcomer_end = ticks + left_s * 1000 if left_s > 0 else 0


## Tarcza po obronie konta `user`: `left_s` sekund od chwili `ticks`.
func set_shield(user: String, left_s: int, ticks: int) -> void:
	_use(user)
	_shield_end = ticks + left_s * 1000 if left_s > 0 else 0


func _use(user: String) -> void:
	if user == _user:
		return
	_user = user
	_until_ready = false
	_newcomer_end = 0
	_shield_end = 0


func is_active(ticks: int) -> bool:
	return _until_ready or left_ms(ticks) > 0


## Ile jeszcze trwa ochrona, która skończy się później (ms); przy ochronie do gotowości zamku liczba nic nie znaczy.
func left_ms(ticks: int) -> int:
	return maxi(0, maxi(_newcomer_end, _shield_end) - ticks)


## Wiersz dymku: czas do końca albo, gdy końca nie znamy, sam opis.
func text(ticks: int) -> String:
	if _until_ready:
		return Lang.t(READY_TEXT)
	@warning_ignore("integer_division")
	return Lang.t(LEFT_TEXT) % SeasonText.duration(left_ms(ticks) / 1000)
