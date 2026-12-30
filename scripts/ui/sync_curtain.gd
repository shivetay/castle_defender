class_name SyncCurtain
extends RefCounted
## Logika zasłony ładowania przy synchronizacji z serwerem (#316) i po Pomiń w bitwie, bez renderowania (rysuje ją
## SyncLoaderPanel). Bez zasłony gracz widział zamek z telefonu, a chwilę później, gdy serwer oddał
## nowszy zamek, scena przeładowywała się z innym: ekran migał.
## STARTUP: każdy start z serwerem (#502); zasłona czeka na odpowiedź o zamku, brak sieci albo
## STARTUP_MAX_S, więc gracz nie widzi zamku z telefonu, który serwer zaraz podmieni.
## RESTORE: zamek z serwera właśnie się wczytuje; zasłona stoi do przeładowania sceny, a w nowej
## scenie znika po MIN_VISIBLE_S.
## BATTLE: gracz pominął bitwę (#260); zasłona z pojedynkiem rycerzy stoi do wyniku z serwera
## (najwyżej REPLY_MAX_S), a gdy bitwę liczy telefon, aż policzy jej resztę. Bez niej gra wyglądała na zawieszoną.
## Każda zasłona stoi co najmniej MIN_VISIBLE_S (pojedynek BATTLE_MIN_S), żeby sama nie mignęła.

enum Mode { HIDDEN, STARTUP, RESTORE, BATTLE }

## Najdłuższe czekanie na serwer na starcie (s); potem gra rusza z zamkiem z telefonu.
const STARTUP_MAX_S := 10.0
## Najkrótszy czas na ekranie (s).
const MIN_VISIBLE_S := 0.8
## Pojedynek po Pomiń stoi dłużej, żeby zdążył paść cios i dało się przeczytać tekst (s).
const BATTLE_MIN_S := 1.6
## Najdłuższe czekanie na odpowiedź serwera o wyniku ataku (s); potem widać zamek i komunikat o gońcu.
const REPLY_MAX_S := 10.0
## Co ile sekund zmienia się tekst klimatyczny i klatka kowala (SmithIcon).
const LINE_S := 1.6
const HAMMER_S := 0.2
## Kolejność klatek kowala: zamach, uderzenie z iskrami, powrót.
const HAMMER_CYCLE: Array[int] = [SmithIcon.Frame.UP, SmithIcon.Frame.MID, SmithIcon.Frame.HIT,
		SmithIcon.Frame.HIT, SmithIcon.Frame.MID]
## Teksty klimatyczne, po kolei w kółko (zawsze od pierwszego).
const LINES: Array[String] = [
	"Rozkręcamy życie na zamku",
	"Kowal rozpala palenisko",
	"Strażnicy obejmują warty",
	"Kmiecie wracają z pól",
	"Kronikarz spisuje dzieje grodu",
	"Liczymy worki w spichlerzu",
	"Łucznicy napinają cięciwy",
	"Sprawdzamy, czy mury stoją",
]

## Pojedynek (DuelIcon): klatki [nogi, ręka, odległość od środka]. Najpierw szarża, potem ciosy w kółko.
const DUEL_S := 0.12
const CHARGE: Array[Vector3i] = [
	Vector3i(DuelIcon.Legs.STRETCH, DuelIcon.Arm.UP, 24), Vector3i(DuelIcon.Legs.GATHER, DuelIcon.Arm.UP, 18),
	Vector3i(DuelIcon.Legs.STRETCH, DuelIcon.Arm.UP, 12), Vector3i(DuelIcon.Legs.GATHER, DuelIcon.Arm.UP, 7),
	Vector3i(DuelIcon.Legs.STRETCH, DuelIcon.Arm.MID, 3),
]
const BLOWS: Array[Vector3i] = [
	Vector3i(DuelIcon.Legs.STAND, DuelIcon.Arm.HIT, 0), Vector3i(DuelIcon.Legs.STAND, DuelIcon.Arm.HIT, 0),
	Vector3i(DuelIcon.Legs.STAND, DuelIcon.Arm.MID, 1), Vector3i(DuelIcon.Legs.GATHER, DuelIcon.Arm.UP, 3),
	Vector3i(DuelIcon.Legs.STAND, DuelIcon.Arm.UP, 3), Vector3i(DuelIcon.Legs.GATHER, DuelIcon.Arm.MID, 1),
]
## Teksty po Pomiń, po kolei w kółko.
const BATTLE_LINES: Array[String] = [
	"Rycerze ścierają się w polu",
	"Szczęk mieczy niesie się po dolinie",
	"Chorąży wypatruje zwycięzcy",
	"Konie rwą się do szarży",
	"Kronikarz ostrzy pióro",
	"Goniec siodła konia z wieścią",
]

var mode: int = Mode.HIDDEN
## Czas od pokazania zasłony (s).
var elapsed := 0.0
## Powód czekania minął; zasłona zniknie, gdy minie MIN_VISIBLE_S.
var _done := false
## Chwila (`elapsed`), w której zasłona przestaje czekać; INF, gdy czeka bez limitu.
var _deadline := INF


## Czy na starcie czekać na serwer: zawsze, gdy serwer jest skonfigurowany (#502). Zamek wraca nie tylko
## po reinstalacji: serwer podbija rewizję także sam (np. łup z obrony), a zapis z telefonu mógł nie
## dostać odpowiedzi przed zamknięciem gry. Bez sieci zasłona schodzi od razu (on_net_state).
static func waits_at_start(net_enabled: bool) -> bool:
	return net_enabled


func is_visible() -> bool:
	return mode != Mode.HIDDEN


func start_waiting() -> void:
	_start(Mode.STARTUP, STARTUP_MAX_S)


func _start(new_mode: int, deadline: float) -> void:
	mode = new_mode
	elapsed = 0.0
	_done = false
	_deadline = deadline


## Gracz pominął bitwę: pojedynek stoi, dopóki liczy się jej reszta.
func start_battle() -> void:
	_start(Mode.BATTLE, INF)


## Bitwa policzona, a wynik ataku poszedł na serwer: od teraz zasłona czeka najwyżej REPLY_MAX_S.
func await_reply() -> void:
	if mode == Mode.BATTLE:
		_deadline = elapsed + REPLY_MAX_S


## Resztę pominiętej bitwy liczy serwer (ADR 0251): zasłona stoi najwyżej REPLY_MAX_S od Pomiń, potem widać zamek.
func await_server() -> void:
	if mode == Mode.BATTLE:
		_deadline = REPLY_MAX_S


## Wynik pominiętej bitwy jest gotowy do pokazania. Innych zasłon nie rusza.
func finish_battle() -> void:
	if mode == Mode.BATTLE:
		_done = true


## Zamek z serwera się wczytuje. Zasłona, która już stoi, nie zaczyna liczyć od nowa.
func start_restore() -> void:
	if mode == Mode.HIDDEN:
		elapsed = 0.0
	mode = Mode.RESTORE
	_done = false
	_deadline = INF


## Powód czekania minął (np. nowa scena po przywróceniu jest gotowa).
func finish() -> void:
	if mode != Mode.HIDDEN:
		_done = true


func on_net_state(st: int) -> void:
	if mode == Mode.STARTUP and (st == SupabaseClient.State.OFFLINE or st == SupabaseClient.State.DISABLED):
		_done = true


## Serwer odpowiedział o zamku i nic nie wraca (albo odczyt się nie udał).
func on_castle_checked() -> void:
	if mode == Mode.STARTUP:
		_done = true


## Upływ czasu; zwraca true, gdy zasłona właśnie zniknęła.
func advance(delta: float) -> bool:
	if mode == Mode.HIDDEN:
		return false
	elapsed += delta
	if elapsed >= _deadline:
		_done = true
	if _done and elapsed >= (BATTLE_MIN_S if mode == Mode.BATTLE else MIN_VISIBLE_S):
		mode = Mode.HIDDEN
		_done = false
		return true
	return false


## Klatka kowala (SmithIcon.Frame) w tej chwili.
func smith_frame() -> int:
	return HAMMER_CYCLE[int(elapsed / HAMMER_S) % HAMMER_CYCLE.size()]


## Klatka pojedynku w tej chwili: nogi, ręka i odległość od środka (DuelIcon.draw).
func duel_frame() -> Vector3i:
	var i := int(elapsed / DUEL_S)
	return CHARGE[i] if i < CHARGE.size() else BLOWS[(i - CHARGE.size()) % BLOWS.size()]


func line() -> String:
	var lines := BATTLE_LINES if mode == Mode.BATTLE else LINES
	return Lang.t(lines[int(elapsed / LINE_S) % lines.size()])
