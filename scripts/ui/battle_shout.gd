class_name BattleShout
extends RefCounted
## Okrzyki generała ataku w dymku pod jego medalionem: na start, gdy wojsko idzie prosto na donżon
## (BattleConfig.KEEP_FIRST_S, ADR 0257), i na odwrót. Każdy pada najwyżej raz na bitwę. Tylko wygląd: czyta
## BattleView.Shown i nie wpływa na symulację.

enum Moment { NONE, START, KEEP, RETREAT }

## Czas okrzyku na ekranie, taki sam przy każdym tempie bitwy.
const SHOW_MS := 3000
## W tylu ostatnich sekundach limitu generał woła do odwrotu.
const LAST_S := 10
## Po dwa teksty na moment (Moment); wybiera rodzaj generała, więc ten sam woła zawsze tak samo.
const LINES: Dictionary[int, Array] = {
	Moment.START: ["Do ataku!", "Naprzód marsz!"],
	Moment.KEEP: ["Zmiażdżyć ich!", "Na donżon!"],
	Moment.RETREAT: ["Odwrót!", "Wycofać się!"],
}

## Ostatni okrzyk i chwila (ms), do której go widać.
var _moment: int = Moment.NONE
var _until_ms := 0


## Okrzyk do pokazania (Moment) w chwili `now_ms` przy stanie bitwy `shown`.
func update(shown: BattleView.Shown, now_ms: int) -> int:
	if shown.winner != Battle.Winner.NONE:
		return Moment.NONE
	var due := _due(shown)
	if due > _moment:
		_moment = due
		_until_ms = now_ms + SHOW_MS
	return _moment if now_ms < _until_ms else Moment.NONE


## Najpóźniejszy moment, który już nadszedł. Gdy armia zdobywa donżon, nikt nie woła do odwrotu.
static func _due(shown: BattleView.Shown) -> int:
	var last := shown.tick >= (BattleConfig.TIME_LIMIT_S - LAST_S) * BattleConfig.TICK_HZ
	if (shown.retreating or last) and not shown.capturing:
		return Moment.RETREAT
	return Moment.KEEP if shown.tick >= BattleConfig.KEEP_FIRST_S * BattleConfig.TICK_HZ else Moment.START


## Tekst okrzyku `moment` generała `kind` (Generals.Kind) w języku gry; pusty bez okrzyku albo bez generała.
static func text(moment: int, kind: int) -> String:
	if kind < 0 or not LINES.has(moment):
		return ""
	var lines: Array = LINES[moment]
	return Lang.t(str(lines[kind % lines.size()]))
