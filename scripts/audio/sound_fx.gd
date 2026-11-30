class_name SoundFx
extends Node
## Dźwięki (#475, #476, ADR 0031): klik przycisku, powiadomienie i gwar zamku. Próbki to pliki WAV
## z `assets/sfx/` (`tools/make_sfx.py`), wczytane raz. Klik i powiadomienie grają na szynie SFX,
## pętla gwaru na szynie Ambient (ciszej) i płynnie cichnie, gdy gracz nie patrzy na swój zamek.
## main.gd tworzy jeden węzeł i woła `SoundFx.click()` / `SoundFx.notify()` z dowolnego miejsca.
## Gdy węzła nie ma (testy logiki), wywołania nic nie robią. Dźwięk nie wpływa na logikę gry ani bitwy.

const BUS := "SFX"
## Próbki wczytywane w `_ready` (bez preload: paczka weryfikatora ma tylko skrypty, bez assets/).
const CLICK_PATH := "res://assets/sfx/click.wav"
const NOTIFY_PATH := "res://assets/sfx/notify.wav"
const AMBIENT_PATH := "res://assets/sfx/ambient.wav"
const AMBIENT_BUS := "Ambient"
## Gwar jest tłem: wyraźnie ciszej niż klik i powiadomienie.
const AMBIENT_VOLUME_DB := -12.0
## Czas płynnego wejścia i wyciszenia gwaru (s).
const AMBIENT_FADE_S := 0.5
## Szybkie kliki nakładają się zamiast się ucinać.
const CLICK_POLYPHONY := 4
## Kilka komunikatów w krótkim odstępie (np. dwie budowy w jednej klatce) daje jeden dźwięk.
const NOTIFY_GAP_MS := 600

## Węzeł w drzewie, do którego trafiają statyczne wywołania.
static var current: SoundFx = null

## Przełącznik Dźwięk: wł./wył. w Ustawieniach (profil gracza).
var enabled := true
## Licznik odtworzeń (do testów).
var clicks := 0
var notifies := 0
## Czy gracz jest w zamku: bez bitwy, ekranu tytułowego, panelu nakładkowego i aplikacji w tle.
## Ustawia main.gd co klatkę.
var in_castle := false
## Bieżąca głośność gwaru 0..1 (liniowo), dąży do `ambient_target()`.
var ambient_gain := 0.0

var _last_notify_ms := -NOTIFY_GAP_MS
var _click: AudioStreamPlayer
var _notify: AudioStreamPlayer
var _ambient: AudioStreamPlayer


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	var bus := ensure_bus()
	_click = _player(load(CLICK_PATH) as AudioStream, bus, CLICK_POLYPHONY)
	_notify = _player(load(NOTIFY_PATH) as AudioStream, bus, 1)
	_ambient = _player(load(AMBIENT_PATH) as AudioStream, ensure_ambient_bus(), 1)
	_ambient.volume_db = linear_to_db(0.0)


## Gwar zamku: głośność dąży do celu, odtwarzacz stoi, gdy jest cisza (bez kosztu miksowania).
func _process(delta: float) -> void:
	ambient_gain = step_gain(ambient_gain, ambient_target(), delta)
	if _ambient == null:
		return
	if ambient_gain <= 0.0:
		if _ambient.playing:
			_ambient.stop()
		return
	_ambient.volume_db = linear_to_db(ambient_gain)
	if not _ambient.playing:
		_ambient.play()


## Docelowa głośność gwaru: 1 w zamku przy włączonym dźwięku, inaczej 0.
func ambient_target() -> float:
	return 1.0 if enabled and in_castle else 0.0


## Krok płynnej zmiany głośności: pełne przejście 0↔1 trwa AMBIENT_FADE_S.
static func step_gain(gain: float, target: float, delta: float) -> float:
	return move_toward(gain, target, delta / AMBIENT_FADE_S)


func _player(stream: AudioStream, bus: String, polyphony: int) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = bus
	p.max_polyphony = polyphony
	add_child(p)
	return p


## Szyna SFX (do późniejszej regulacji głośności) tworzona w kodzie, bez pliku układu szyn.
static func ensure_bus() -> String:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, "Master")
	return BUS


## Szyna gwaru, ciszej niż SFX, wysyłana do Master.
static func ensure_ambient_bus() -> String:
	var i := AudioServer.get_bus_index(AMBIENT_BUS)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, AMBIENT_BUS)
		AudioServer.set_bus_send(i, "Master")
	AudioServer.set_bus_volume_db(i, AMBIENT_VOLUME_DB)
	return AMBIENT_BUS


## Klik przycisku: każde zadziałanie przycisku (puszczenie palca na tym samym przycisku).
static func click() -> void:
	if current != null:
		current.play_click()


## Powiadomienie: koniec budowy, badania, szkolenia, raport z bitwy, atak na zamek.
static func notify() -> void:
	if current != null:
		current.play_notify(Time.get_ticks_msec())


## Czy zagrać klik. Zwraca true, gdy dźwięk poszedł.
func play_click() -> bool:
	if not enabled:
		return false
	clicks += 1
	if _click != null:
		_click.play()
	return true


## Czy zagrać powiadomienie o czasie `now_ms` (ms od startu gry). Zwraca true, gdy dźwięk poszedł.
func play_notify(now_ms: int) -> bool:
	if not enabled or now_ms - _last_notify_ms < NOTIFY_GAP_MS:
		return false
	_last_notify_ms = now_ms
	notifies += 1
	if _notify != null:
		_notify.play()
	return true
